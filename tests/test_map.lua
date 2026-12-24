-- Map contract: rendered tiles only, without invoking terrain callbacks.
local support = dofile("tests/support/load_addon.lua")
local fixture = dofile("tests/support/combat_fixture.lua")
local collector = support.load_collector()
local scenario = fixture.create()

local map = scenario.map
local snapshot = collector.capture(scenario.game_state)

assert(#snapshot.map.visible_tiles == 4, "only rendered tiles")
local found_unseen_cell = false
for _, tile in ipairs(snapshot.map.visible_tiles) do
  if tile.x == scenario.unseen_enemy.x and tile.y == scenario.unseen_enemy.y then
    found_unseen_cell = true
  end
  if tile.x == scenario.stealthed_enemy.x and tile.y == scenario.stealthed_enemy.y then
    assert(tile.actor_uid == nil, "concealed actor not exposed on visible tile")
  end
end
assert(not found_unseen_cell, "unseen cell excluded")
local hazard = snapshot.map.hazards[1]
assert(#hazard.visible_cells == 1 and hazard.visible_cells[1].x == scenario.visible_enemy.x)

-- A dynamic terrain rule may execute arbitrary engine logic; leave it unknown.
local metatable = getmetatable(map)
local original_lookup = metatable.__call
local callback_calls = 0
local function dynamic_callback()
  callback_calls = callback_calls + 1
  return true
end
metatable.__call = function(game_map, x, y, layer)
  if
    layer == game_map.TERRAIN
    and x == scenario.visible_enemy.x
    and y == scenario.visible_enemy.y
  then
    return { name = "door", block_move = dynamic_callback, block_sight = dynamic_callback }
  end
  return original_lookup(game_map, x, y, layer)
end
local updated = collector.capture(scenario.game_state)
local door = updated.map.visible_tiles[2]
assert(door.terrain == "door" and door.dynamic_passability and door.dynamic_sight)
assert(door.blocks_move == nil and door.blocks_sight == nil, "dynamic values unknown")
assert(callback_calls == 0, "do not call dynamic callbacks")
metatable.__call = original_lookup

-- The engine can represent one actor in more than one cell.
scenario.actors_by_cell[scenario.cell_index(scenario.pet.x, scenario.pet.y)] =
  scenario.visible_enemy
local deduplicated = collector.capture(scenario.game_state)
assert(#deduplicated.actors == 1, "deduplicate actor references")
assert(scenario.perception_calls() == 0)
print("PASS: rendered tiles, hazards, dynamic terrain, actor deduplication")
