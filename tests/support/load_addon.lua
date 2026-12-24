-- Resolve the same files on disk that T-Engine mounts in its virtual filesystem.
local support = {}
local DATA_DIRECTORY = "tome-coach-log/data"
local MODULE_DIRECTORY = DATA_DIRECTORY .. "/collector"

function support.load_collector()
  return assert(loadfile(DATA_DIRECTORY .. "/collector.lua"))(MODULE_DIRECTORY)
end

function support.load_module(name, ...)
  return assert(loadfile(MODULE_DIRECTORY .. "/" .. name .. ".lua"))(...)
end

return support
