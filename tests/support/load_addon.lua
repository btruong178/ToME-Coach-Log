-- Load the self-contained collector from the repository root.
local support = {}

function support.load_collector()
  return assert(loadfile("tome-coach-log/data/collector.lua"))()
end

return support
