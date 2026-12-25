-- Integration-style contract: collect a complete synthetic game in one call.
local support = dofile("tests/support/load_addon.lua")
local fixture = dofile("tests/support/combat_fixture.lua")
local collector = support.load_collector()
local scenario = fixture.create()

local snapshot = collector.capture(scenario.game_state)
assert(snapshot.game_version == "1.7.6", "game version")
assert(snapshot.engine_turn == 49965, "engine turn")
assert(snapshot.zone.id == "ruins-kor-pul" and snapshot.zone.floor == 2, "zone")
assert(snapshot.player.uid == scenario.player.uid, "player identity")
assert(snapshot.player.life == scenario.player.life, "player health")
assert(#snapshot.actors == 2, "only living visible non-player actors")
assert(snapshot.actors[1].uid == scenario.visible_enemy.uid, "visible enemy")
assert(snapshot.actors[2].uid == scenario.pet.uid, "visible pet")
assert(
  snapshot.map.width == scenario.map.w and snapshot.map.height == scenario.map.h,
  "map dimensions"
)
assert(#snapshot.map.hazards[1].visible_cells == 1, "only visible hazard cells")
assert(
  #snapshot.recent_log == 2 and scenario.log_requested_limit() == 40,
  "existing log, limited to 40 lines"
)

-- A snapshot is not a handle to the live game objects.
snapshot.player.effects[1].parameters.power = 0
snapshot.actors[1].talents[1].cooldown_remaining = 0
assert(scenario.player.tmp.EFF_CONFUSED.power == 50, "effect parameters copied")
assert(scenario.visible_enemy.talents_cd.T_BOLT == 5, "cooldown copied")
assert(scenario.player.talents_cd.T_ATTACK == 3, "collection never changes cooldown")

-- Loading or changing levels can leave the map incomplete.
assert(collector.capture(nil) == nil)
assert(collector.capture({}) == nil)
scenario.map.finished = false
assert(collector.capture(scenario.game_state) == nil, "unfinished map")
assert(scenario.perception_calls() == 0, "never make fresh perception checks")
-- The single-file collector does not depend on a virtual module loader.
local engine_entry = assert(loadfile("tome-coach-log/data/collector.lua"))
local engine_environment = setmetatable({
  loadfile = function()
    error("collector must not load another file")
  end,
  require = function()
    error("collector must not require another module")
  end,
}, { __index = _G })
setfenv(engine_entry, engine_environment)
local engine_collector = engine_entry()
assert(
  type(engine_collector.capture) == "function" and type(engine_collector.visible) == "function"
)
print("PASS: complete snapshot, log, read-only copies, and incomplete game state")
