-- Visibility: never make a fresh perception roll to reveal hidden actors.
local support = dofile("tests/support/load_addon.lua")
local fixture = dofile("tests/support/combat_fixture.lua")
local collector = support.load_collector()
local scenario = fixture.create()

local player = scenario.player
local hidden = scenario.stealthed_enemy
local enemy = scenario.visible_enemy

assert(collector.visible(player, enemy), "ordinary actor")
assert(not collector.visible(player, hidden), "uncached stealth")
player.can_see_cache = {
  [hidden] = { ["nil/nil"] = { true } },
  [enemy] = { ["nil/nil"] = { false } },
}
assert(collector.visible(player, hidden), "cached visible actor")
assert(not collector.visible(player, enemy), "cached invisible actor")
player.can_see_cache = nil
player.blind = 1
assert(not collector.visible(player, enemy), "blind player")
assert(collector.visible(player, player), "player sees self")
player.blind = nil
enemy.invisible = 1
assert(not collector.visible(player, enemy), "uncached invisibility")
assert(scenario.perception_calls() == 0, "canSee must never be called")
print("PASS: cached perception, concealment, blindness, no RNG roll")
