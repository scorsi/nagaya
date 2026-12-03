-- Required by smoke.lua: a script loads the Lua modules next to it.
local M = {}

---Waits until every machine reached multi-user.target.
function M.all_up()
  for _, name in ipairs(machines()) do
    machine(name):wait_for_unit("multi-user.target", { timeout = 120 })
  end
end

return M
