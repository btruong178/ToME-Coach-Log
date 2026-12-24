-- Actor records are used for both the player and other visible actors.
-- Dependencies are supplied by collector.lua; this file does not load the game.
local read, talents = ...
local actors = {}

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
  local stats = read.pick_fields(actor, STAT_FIELDS)
  for _, getter_name in ipairs(STAT_GETTERS) do
    stats[getter_name] = read.primitive_value(read.call_method(actor, getter_name))
  end

  stats.resists = read.copy_values(actor.resists, 0)
  stats.effective_resists = {}
  for _, damage_type in ipairs(DAMAGE_TYPES) do
    stats.effective_resists[damage_type] =
      read.primitive_value(read.call_method(actor, "combatGetResist", damage_type))
  end
  stats.resists_pen = read.copy_values(actor.resists_pen, 0)
  stats.inc_damage = read.copy_values(actor.inc_damage, 0)
  stats.damage_affinity = read.copy_values(actor.damage_affinity, 0)
  return stats
end

-- Resource definitions tell us which engine getters belong to each resource.
local function collect_resources(actor)
  local resources = {}
  for _, definition in ipairs(actor.resources_def or {}) do
    if
      not definition.hidden_resource
      and (not definition.talent or read.call_method(actor, "knowTalent", definition.talent))
    then
      resources[definition.short_name] = {
        value = read.primitive_value(read.call_method(actor, definition.getFunction)),
        max = read.primitive_value(read.call_method(actor, definition.getMaxFunction)),
        min = read.primitive_value(read.call_method(actor, definition.getMinFunction)),
        regen = read.primitive_value(actor[definition.regen_prop or ""]),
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
      name = read.plain_text(definition.desc or definition.name or effect_id),
      internal_name = read.primitive_value(definition.name),
      type = read.primitive_value(definition.type),
      status = read.primitive_value(definition.status),
      subtype = read.copy_values(definition.subtype, 0),
      duration = read.primitive_value(effect.dur),
      parameters = read.copy_values(effect, 0),
    }
  end
  table.sort(effects, read.compare_record_ids)
  return effects
end

--- Return a new actor record; the caller is responsible for visibility checks.
function actors.collect(actor)
  local descriptor = actor.descriptor or {}
  return {
    uid = read.primitive_value(actor.uid),
    name = read.plain_text(read.call_method(actor, "getName") or actor.name),
    level = actor.level,
    rank = actor.rank,
    type = read.primitive_value(actor.type),
    subtype = read.primitive_value(actor.subtype),
    race = read.primitive_value(descriptor.subrace),
    class = read.primitive_value(descriptor.subclass),
    x = actor.x,
    y = actor.y,
    life = actor.life,
    max_life = actor.max_life,
    dead = actor.dead and true or false,
    summon_time = read.primitive_value(actor.summon_time),
    stats = collect_stats(actor),
    resources = collect_resources(actor),
    effects = collect_effects(actor),
    talents = talents.collect(actor),
  }
end

return actors
