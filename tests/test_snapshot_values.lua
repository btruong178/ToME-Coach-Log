-- Pure Lua helpers: handle optional engine metadata conservatively.
local support = dofile("tests/support/load_addon.lua")
local read = support.load_module("snapshot_values")

assert(read.primitive_value(false) == false and read.primitive_value(0) == 0)
assert(read.primitive_value({}) == nil and read.primitive_value(function() end) == nil)
assert(read.plain_text("#BLUE#Fire Drake#LAST#") == "Fire Drake")
assert(read.plain_text(nil) == nil)
local object = { health = 100, hidden = 20, active = false }
function object:getHealth(bonus)
  return self.health + bonus
end
function object:fail()
  error("unavailable")
end
assert(read.call_method(object, "getHealth", 5) == 105)
assert(read.call_method(object, "missing") == nil and read.call_method(object, "fail") == nil)
local picked = read.pick_fields(object, { "health", "active" })
assert(picked.health == 100 and picked.active == false and picked.hidden == nil)
local original =
  { life = 300, __private = 1, resists = { fire = 25 }, instance = { __CLASSNAME = "Actor" } }
local shallow = read.copy_values(original, 0)
assert(shallow.life == 300 and shallow.resists == nil)
local copied = read.copy_values(original, 1)
assert(copied.resists.fire == 25 and copied.__private == nil and copied.instance == nil)
copied.resists.fire = 0
assert(original.resists.fire == 25, "nested copy has no shared reference")
print("PASS: primitive values, safe method calls, markup, and bounded copies")
