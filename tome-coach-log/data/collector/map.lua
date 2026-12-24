-- Read rendered terrain, visible actors, and visible hazard cells.
local read, actors, visibility = ...
local map_collector = {}

-- The engine uses a flattened numeric index for rendered field-of-view cells.
local function collect_seen_indices(game_map)
  local seen_indices = {}
  for index, visibility in pairs(game_map.seens or {}) do
    if type(index) == "number" and visibility and visibility ~= 0 then
      seen_indices[#seen_indices + 1] = index
    end
  end
  table.sort(seen_indices)
  return seen_indices
end

-- Dynamic terrain flags are left unknown rather than invoking engine callbacks.
local function collect_tile(game_map, x, y)
  local terrain = game_map(x, y, game_map.TERRAIN)
  local tile = {
    x = x,
    y = y,
    terrain = read.plain_text(terrain and terrain.name),
  }

  if terrain and type(terrain.block_move) == "function" then
    tile.dynamic_passability = true
  else
    tile.blocks_move = terrain and terrain.block_move and true or false
  end
  if terrain and type(terrain.block_sight) == "function" then
    tile.dynamic_sight = true
  else
    tile.blocks_sight = terrain and terrain.block_sight and true or false
  end
  return tile
end

local function collect_visible_actor(actor, player, x, y)
  local record = actors.collect(actor)
  record.reaction = read.call_method(actor, "reactionToward", player)
  record.friendly = type(record.reaction) == "number" and record.reaction > 0 or false
  record.distance = core.fov.distance(player.x, player.y, x, y)
  record.summoner_uid = actor.summoner and read.primitive_value(actor.summoner.uid)
  return record
end

--- Return visible tile records and visible living actors as two separate lists.
function map_collector.collect_visible(game_map, player)
  local visible_tiles = {}
  local visible_actors = {}
  local actors_seen = {}

  for _, index in ipairs(collect_seen_indices(game_map)) do
    -- Flat index = x + y * map width (zero-based coordinates).
    local x = index % game_map.w
    local y = math.floor(index / game_map.w)
    if x >= 0 and y >= 0 and x < game_map.w and y < game_map.h then
      local tile = collect_tile(game_map, x, y)
      local actor = game_map(x, y, game_map.ACTOR)
      if
        actor
        and actor ~= player
        and not actor.dead
        and not actors_seen[actor]
        and visibility.is_actor_visible(player, actor)
      then
        actors_seen[actor] = true
        local record = collect_visible_actor(actor, player, x, y)
        visible_actors[#visible_actors + 1] = record
        tile.actor_uid = record.uid
      end
      visible_tiles[#visible_tiles + 1] = tile
    end
  end
  return visible_tiles, visible_actors
end

local function compare_coordinates(first, second)
  if first.x == second.x then
    return first.y < second.y
  end
  return first.x < second.x
end

--- Collect area effects, keeping only their rendered cells.
function map_collector.collect_hazards(game_map)
  local hazards = {}
  for _, effect in ipairs(game_map.effects or {}) do
    local visible_cells = {}
    for x, column in pairs(effect.grids or {}) do
      for y, _ in pairs(column) do
        if game_map.seens(x, y) and game_map.seens(x, y) ~= 0 then
          visible_cells[#visible_cells + 1] = { x = x, y = y }
        end
      end
    end

    -- Do not expose cells belonging to hazards outside the player's field of view.
    if #visible_cells > 0 then
      table.sort(visible_cells, compare_coordinates)
      hazards[#hazards + 1] = {
        duration = effect.duration,
        damage_type = read.primitive_value(effect.damtype),
        damage = read.primitive_value(effect.dam),
        friendly_fire = read.primitive_value(effect.friendlyfire),
        self_fire = read.primitive_value(effect.selffire),
        visible_cells = visible_cells,
      }
    end
  end
  return hazards
end

return map_collector
