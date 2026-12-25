-- Coach Log's read-only tactical snapshot collector.
-- Read capture() at the bottom first, then follow its calls into the sections above.
-- All implementation helpers are local; only capture and visible are public.

-- ============================================================================
-- 1. Shared value and method helpers
-- ============================================================================

-- Extract plain values from T-Engine objects without copying internal references.

-- Call an optional engine method with its receiver and any arguments.
-- pcall protects against getter errors; it does not prevent side effects.
local function call_method(object, method_name, ...)
  if not object or type(object[method_name]) ~= "function" then
    return nil
  end

  local success, value = pcall(object[method_name], object, ...)
  if success then
    return value
  end
  return nil
end

-- Preserve false and zero; unsupported types become nil.
local function primitive_value(value)
  local value_type = type(value)
  if value_type == "number" or value_type == "boolean" or value_type == "string" then
    return value
  end
  return nil
end

-- Strip T-Engine inline color markup from display text.
local function plain_text(value)
  if value == nil then
    return nil
  end
  local cleaned_text = tostring(value):gsub("#[^#]+#", "")
  return cleaned_text
end

-- Copy an explicit allowlist of fields, not the entire engine object.
local function pick_fields(object, field_names)
  local fields = {}
  if object then
    for _, field_name in ipairs(field_names) do
      fields[field_name] = primitive_value(object[field_name])
    end
  end
  return fields
end

-- Copy only primitive data and optionally descend into plain tables.
-- Internal fields and engine class objects are excluded from the snapshot.
local function copy_values(source, remaining_depth)
  local copied_values = {}
  if type(source) ~= "table" then
    return copied_values
  end

  for key, value in pairs(source) do
    local key_type = type(key)
    if (key_type == "string" or key_type == "number") and not tostring(key):match("^__") then
      if primitive_value(value) ~= nil then
        copied_values[tostring(key)] = value
      elseif type(value) == "table" and remaining_depth > 0 and not value.__CLASSNAME then
        copied_values[tostring(key)] = copy_values(value, remaining_depth - 1)
      end
    end
  end
  return copied_values
end

-- Stable string ordering makes repeated snapshots and tests predictable.
local function compare_record_ids(first, second)
  return first.id < second.id
end

-- ============================================================================
-- 2. Talent records
-- ============================================================================

-- Talent metadata and current cooldowns; no talent is activated here.

-- Only literal costs are copied. Do not evaluate arbitrary cost functions.
local function collect_resource_costs(actor, definition)
  local costs = {}
  for _, resource in ipairs(actor.resources_def or {}) do
    local cost = primitive_value(definition[resource.short_name])
    if cost ~= nil then
      costs[resource.short_name] = cost
    end
  end
  return costs
end

local function collect_talent(actor, talent_id, raw_level, definition)
  local record = {
    id = tostring(talent_id),
    name = plain_text(definition.name),
    mode = definition.mode,
    category = definition.type and definition.type[1],
    raw_level = raw_level,
    effective_level = primitive_value(call_method(actor, "getTalentLevel", talent_id)),
    cooldown_remaining = (actor.talents_cd or {})[talent_id] or 0,
    sustained = (actor.sustain_talents or {})[talent_id] ~= nil,
  }

  -- Literal metadata is safe; dynamic UI getters still need live-game verification.
  record.range = primitive_value(call_method(actor, "getTalentRange", definition))
  record.radius = primitive_value(call_method(actor, "getTalentRadius", definition))
  record.base_cooldown = primitive_value(call_method(actor, "getTalentCooldown", definition))
  record.resource_costs = collect_resource_costs(actor, definition)
  record.speed = primitive_value(definition.speed)
  record.no_energy = primitive_value(definition.no_energy)
  record.is_cooling_down = record.cooldown_remaining > 0
  record.description = type(definition.info) == "string" and plain_text(definition.info) or nil
  return record
end

--- Collect known, non-hidden talents in stable ID order.
--- A zero cooldown means no recorded cooldown, not necessarily usable.
local function collect_talents(actor)
  local talents = {}
  for talent_id, raw_level in pairs(actor.talents or {}) do
    local definition = (actor.talents_def or {})[talent_id]
    if definition and raw_level > 0 and not definition.hide and not definition.is_hidden then
      talents[#talents + 1] = collect_talent(actor, talent_id, raw_level, definition)
    end
  end
  table.sort(talents, compare_record_ids)
  return talents
end

-- ============================================================================
-- 3. Actor records: stats, resources, effects, and talents
-- ============================================================================

-- Actor records are used for both the player and other visible actors.

-- Engine field and getter names are kept verbatim as snapshot keys.
local STAT_FIELDS = {
  "life",
  "max_life",
  "die_at",
  "life_regen",
  "healing_factor",
  "global_speed",
  "combat_physspeed",
  "combat_spellspeed",
  "combat_mindspeed",
  "movement_speed",
  "combat_armor",
  "combat_armor_hardiness",
  "combat_def",
  "combat_atk",
  "combat_apr",
  "combat_physcrit",
  "combat_spellcrit",
  "combat_mindcrit",
  "crit_power",
  "stun_immune",
  "pin_immune",
  "confusion_immune",
  "blind_immune",
  "silence_immune",
  "disarm_immune",
  "fear_immune",
  "knockback_immune",
  "teleport_immune",
  "confused",
  "stunned",
  "dazed",
  "pinned",
  "blind",
  "silence",
  "disarmed",
  "sleep",
  "no_healing",
  "invulnerable",
  "unstoppable",
}

local STAT_GETTERS = {
  "getStr",
  "getDex",
  "getCon",
  "getMag",
  "getWil",
  "getCun",
  "combatArmor",
  "combatDefense",
  "combatAttack",
  "combatAPR",
  "combatPhysicalpower",
  "combatSpellpower",
  "combatMindpower",
  "combatPhysicalResist",
  "combatSpellResist",
  "combatMentalResist",
  "combatMovementSpeed",
  "combatFatigue",
  "combatCritPower",
}

local DAMAGE_TYPES = {
  "PHYSICAL",
  "FIRE",
  "COLD",
  "LIGHTNING",
  "ACID",
  "NATURE",
  "BLIGHT",
  "DARKNESS",
  "LIGHT",
  "MIND",
  "ARCANE",
  "TEMPORAL",
}

local function collect_stats(actor)
  local stats = pick_fields(actor, STAT_FIELDS)
  for _, getter_name in ipairs(STAT_GETTERS) do
    stats[getter_name] = primitive_value(call_method(actor, getter_name))
  end

  stats.resists = copy_values(actor.resists, 0)
  stats.effective_resists = {}
  for _, damage_type in ipairs(DAMAGE_TYPES) do
    stats.effective_resists[damage_type] =
      primitive_value(call_method(actor, "combatGetResist", damage_type))
  end
  stats.resists_pen = copy_values(actor.resists_pen, 0)
  stats.inc_damage = copy_values(actor.inc_damage, 0)
  stats.damage_affinity = copy_values(actor.damage_affinity, 0)
  return stats
end

-- Resource definitions tell us which engine getters belong to each resource.
local function collect_resources(actor)
  local resources = {}
  for _, definition in ipairs(actor.resources_def or {}) do
    if
      not definition.hidden_resource
      and (not definition.talent or call_method(actor, "knowTalent", definition.talent))
    then
      resources[definition.short_name] = {
        value = primitive_value(call_method(actor, definition.getFunction)),
        max = primitive_value(call_method(actor, definition.getMaxFunction)),
        min = primitive_value(call_method(actor, definition.getMinFunction)),
        regen = primitive_value(actor[definition.regen_prop or ""]),
        inverted = definition.invert_values and true or false,
      }
    end
  end
  return resources
end

-- Active effects live in actor.tmp; tempeffect_def supplies their metadata.
local function collect_effects(actor)
  local effects = {}
  for effect_id, effect in pairs(actor.tmp or {}) do
    local definition = (actor.tempeffect_def or {})[effect_id] or {}
    effects[#effects + 1] = {
      id = tostring(effect_id),
      name = plain_text(definition.desc or definition.name or effect_id),
      internal_name = primitive_value(definition.name),
      type = primitive_value(definition.type),
      status = primitive_value(definition.status),
      subtype = copy_values(definition.subtype, 0),
      duration = primitive_value(effect.dur),
      parameters = copy_values(effect, 0),
    }
  end
  table.sort(effects, compare_record_ids)
  return effects
end

--- Return a new actor record; the caller is responsible for visibility checks.
local function collect_actor(actor)
  local descriptor = actor.descriptor or {}
  return {
    uid = primitive_value(actor.uid),
    name = plain_text(call_method(actor, "getName") or actor.name),
    level = actor.level,
    rank = actor.rank,
    type = primitive_value(actor.type),
    subtype = primitive_value(actor.subtype),
    race = primitive_value(descriptor.subrace),
    class = primitive_value(descriptor.subclass),
    x = actor.x,
    y = actor.y,
    life = actor.life,
    max_life = actor.max_life,
    dead = actor.dead and true or false,
    summon_time = primitive_value(actor.summon_time),
    stats = collect_stats(actor),
    resources = collect_resources(actor),
    effects = collect_effects(actor),
    talents = collect_talents(actor),
  }
end

-- ============================================================================
-- 4. Actor perception
-- ============================================================================

-- Actor-level perception only. The map collector checks tile visibility first.

local CONCEALMENT_FIELDS = { "stealth", "invisible", "concealment" }

-- This predicate is used only after the tile passes rendered field-of-view checks.
-- Uncached perception checks can roll RNG, so never call canSee ourselves.
local function is_actor_visible(player, actor)
  if actor == player then
    return true
  end

  -- T-Engine stores default perception checks under the "nil/nil" cache key.
  local cached_visibility = player.can_see_cache and player.can_see_cache[actor]
  if cached_visibility and cached_visibility["nil/nil"] then
    return cached_visibility["nil/nil"][1] == true
  end

  -- Without a cached result, conservatively exclude concealment and blindness.
  if player.blind and player.blind ~= 0 then
    return false
  end
  for _, field_name in ipairs(CONCEALMENT_FIELDS) do
    if actor[field_name] and actor[field_name] ~= 0 then
      return false
    end
  end
  return true
end

-- ============================================================================
-- 5. Visible terrain, actors, and hazards
-- ============================================================================

-- Read rendered terrain, visible actors, and visible hazard cells.

-- The engine uses a flattened numeric index for rendered field-of-view cells.
local function collect_seen_indices(game_map)
  local seen_indices = {}
  for index, tile_visibility in pairs(game_map.seens or {}) do
    if type(index) == "number" and tile_visibility and tile_visibility ~= 0 then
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
    terrain = plain_text(terrain and terrain.name),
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
  local record = collect_actor(actor)
  record.reaction = call_method(actor, "reactionToward", player)
  record.friendly = type(record.reaction) == "number" and record.reaction > 0 or false
  record.distance = core.fov.distance(player.x, player.y, x, y)
  record.summoner_uid = actor.summoner and primitive_value(actor.summoner.uid)
  return record
end

--- Return visible tile records and visible living actors as two separate lists.
local function collect_visible_map(game_map, player)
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
        and is_actor_visible(player, actor)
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
local function collect_hazards(game_map)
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
        damage_type = primitive_value(effect.damtype),
        damage = primitive_value(effect.dam),
        friendly_fire = primitive_value(effect.friendlyfire),
        self_fire = primitive_value(effect.selffire),
        visible_cells = visible_cells,
      }
    end
  end
  return hazards
end

-- ============================================================================
-- 6. Public snapshot API and recent log
-- ============================================================================

local collector = {}
local RECENT_LOG_LIMIT = 40

-- Read the existing log display; no log is opened or written by the collector.
local function collect_recent_log(game_state)
  local recent_log = {}
  local log_display = game_state.uiset and game_state.uiset.logdisplay
  for _, line in ipairs(call_method(log_display, "getLines", RECENT_LOG_LIMIT) or {}) do
    recent_log[#recent_log + 1] = plain_text(line)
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
      name = plain_text(game_state.zone and game_state.zone.name),
      id = primitive_value(game_state.zone and game_state.zone.short_name),
      floor = game_state.level.level,
    },
    player = collect_actor(player),
    map = { width = game_map.w, height = game_map.h },
  }

  snapshot.map.visible_tiles, snapshot.actors = collect_visible_map(game_map, player)
  snapshot.map.hazards = collect_hazards(game_map)
  snapshot.recent_log = collect_recent_log(game_state)
  return snapshot
end

-- An actor-specific perception check, not a field-of-view check on its own.
collector.visible = is_actor_visible
return collector
