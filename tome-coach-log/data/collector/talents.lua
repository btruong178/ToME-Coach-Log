-- Talent metadata and current cooldowns; no talent is activated here.
local read = ...
local talent_collector = {}

-- Only literal costs are copied. Do not evaluate arbitrary cost functions.
local function collect_resource_costs(actor, definition)
  local costs = {}
  for _, resource in ipairs(actor.resources_def or {}) do
    local cost = read.primitive_value(definition[resource.short_name])
    if cost ~= nil then
      costs[resource.short_name] = cost
    end
  end
  return costs
end

local function collect_talent(actor, talent_id, raw_level, definition)
  local record = {
    id = tostring(talent_id),
    name = read.plain_text(definition.name),
    mode = definition.mode,
    category = definition.type and definition.type[1],
    raw_level = raw_level,
    effective_level = read.primitive_value(read.call_method(actor, "getTalentLevel", talent_id)),
    cooldown_remaining = (actor.talents_cd or {})[talent_id] or 0,
    sustained = (actor.sustain_talents or {})[talent_id] ~= nil,
  }

  -- Literal metadata is safe; dynamic UI getters still need live-game verification.
  record.range = read.primitive_value(read.call_method(actor, "getTalentRange", definition))
  record.radius = read.primitive_value(read.call_method(actor, "getTalentRadius", definition))
  record.base_cooldown =
    read.primitive_value(read.call_method(actor, "getTalentCooldown", definition))
  record.resource_costs = collect_resource_costs(actor, definition)
  record.speed = read.primitive_value(definition.speed)
  record.no_energy = read.primitive_value(definition.no_energy)
  record.is_cooling_down = record.cooldown_remaining > 0
  record.description = type(definition.info) == "string" and read.plain_text(definition.info) or nil
  return record
end

--- Collect known, non-hidden talents in stable ID order.
--- A zero cooldown means no recorded cooldown, not necessarily usable.
function talent_collector.collect(actor)
  local talents = {}
  for talent_id, raw_level in pairs(actor.talents or {}) do
    local definition = (actor.talents_def or {})[talent_id]
    if definition and raw_level > 0 and not definition.hide and not definition.is_hidden then
      talents[#talents + 1] = collect_talent(actor, talent_id, raw_level, definition)
    end
  end
  table.sort(talents, read.compare_record_ids)
  return talents
end

return talent_collector
