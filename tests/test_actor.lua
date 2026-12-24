-- Actor contract: engine fields and optional getters become record values.
local support = dofile("tests/support/load_addon.lua")
local fixture = dofile("tests/support/combat_fixture.lua")
local collector = support.load_collector()
local scenario = fixture.create()

local snapshot = collector.capture(scenario.game_state)
local player = snapshot.player
assert(player.name == "Fixture" and player.race == "Cornac" and player.class == "Berserker")
assert(player.resources.stamina.value == 100 and player.resources.stamina.max == 138)
assert(player.resources.stamina.min == 0, "zero is valid")
assert(player.effects[1].duration == 3 and player.effects[1].parameters.power == 50)
assert(player.effects[1].status == "detrimental")
assert(player.talents[1].id == "T_ATTACK" and player.talents[1].cooldown_remaining == 3)
assert(player.talents[2].id == "T_HEAL" and player.talents[2].cooldown_remaining == 0)
assert(player.talents[2].effective_level == 2)
assert(snapshot.actors[1].talents[1].cooldown_remaining == 5)
assert(snapshot.actors[2].friendly and snapshot.actors[2].summoner_uid == player.uid)
assert(not snapshot.actors[1].friendly)

-- Hidden or unlearned talents are not included; optional getters may fail.
scenario.player.talents.T_HIDDEN = 2
scenario.player.talents_def.T_HIDDEN = { name = "Hidden", hide = true }
scenario.player.talents.T_UNLEARNED = 0
scenario.player.talents_def.T_UNLEARNED = { name = "Unlearned" }
scenario.player.getTalentRange = function()
  error("unavailable range")
end
local updated = collector.capture(scenario.game_state).player
assert(#updated.talents == 2, "hidden and unlearned talents excluded")
assert(updated.talents[1].range == nil, "failed getter yields unknown")
print("PASS: actor metadata, resources, effects, talents, and optional getters")
