-- Coach Log's public collection API.
-- Read order: this file -> actor.lua / map.lua -> their smaller dependencies.
-- T-Engine mounts addon data at /data-<short_name>. Standalone tests supply a
-- filesystem directory instead; both use the same modules and entry points.
-- Optional first chunk argument overrides the engine path for standalone tests.
local module_directory = ... or "/data-coach-log/collector"

local function load_module(name, ...)
  local path = module_directory .. "/" .. name .. ".lua"
  return assert(loadfile(path))(...)
end

local read = load_module("snapshot_values")
local talents = load_module("talents", read)
local actor = load_module("actor", read, talents)
local visibility = load_module("visibility")
local map = load_module("map", read, actor, visibility)

local collector = {}
local RECENT_LOG_LIMIT = 40

-- Read the existing log display; no log is opened or written by the collector.
local function collect_recent_log(game_state)
  local recent_log = {}
  local log_display = game_state.uiset and game_state.uiset.logdisplay
  for _, line in ipairs(read.call_method(log_display, "getLines", RECENT_LOG_LIMIT) or {}) do
    recent_log[#recent_log + 1] = read.plain_text(line)
  end
  return recent_log
end

--- Capture a new tactical snapshot from the current T-Engine game object.
--- Returns nil before the player and map are ready (e.g. during loading).
--- The snapshot is intended for later rules, not for writing back to the game.
---@param game_state table?
---@return table?
function collector.capture(game_state)
  if not game_state or not game_state.player or not game_state.player.x then
    return nil
  end
  if not game_state.level or not game_state.level.map or not game_state.level.map.finished then
    return nil
  end

  local player = game_state.player
  local game_map = game_state.level.map

  -- Collect the player first, then the surroundings, hazards, and combat log.
  local snapshot = {
    game_version = "1.7.6",
    engine_turn = game_state.turn,
    zone = {
      name = read.plain_text(game_state.zone and game_state.zone.name),
      id = read.primitive_value(game_state.zone and game_state.zone.short_name),
      floor = game_state.level.level,
    },
    player = actor.collect(player),
    map = { width = game_map.w, height = game_map.h },
  }

  snapshot.map.visible_tiles, snapshot.actors = map.collect_visible(game_map, player)
  snapshot.map.hazards = map.collect_hazards(game_map)
  snapshot.recent_log = collect_recent_log(game_state)
  return snapshot
end

-- An actor-specific perception check, not a field-of-view check on its own.
collector.visible = visibility.is_actor_visible
return collector
