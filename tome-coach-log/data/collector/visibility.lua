-- Actor-level perception only. The map collector checks tile visibility first.
local visibility = {}

local CONCEALMENT_FIELDS = { "stealth", "invisible", "concealment" }

-- This predicate is used only after the tile passes rendered field-of-view checks.
-- Uncached perception checks can roll RNG, so never call canSee ourselves.
function visibility.is_actor_visible(player, actor)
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

return visibility
