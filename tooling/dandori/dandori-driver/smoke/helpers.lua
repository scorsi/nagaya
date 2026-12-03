-- Required by smoke.lua: a script loads the Lua modules next to it.
local dandori = require("dandori")

local M = {}

---Waits until every machine reached multi-user.target.
function M.all_up()
  for _, name in ipairs(dandori.machines()) do
    dandori.machine(name):wait_for_unit("multi-user.target", { timeout = 120 })
  end
end

return M
