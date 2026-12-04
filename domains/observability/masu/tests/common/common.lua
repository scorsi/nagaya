-- Helpers masu's system tests share: `require("common")` from any test's script.
local dandori = require("dandori")

local M = {}

---Waits until something listens on a TCP port of the machine.
---@param m Machine
---@param port integer
function M.wait_port(m, port)
  m:wait_until_succeeds(string.format("ss -ltnH 'sport = :%d' | grep -q .", port))
end

---Runs the test pusher (masu-testpush) with the common arguments of the test's data; returns its
---output.
---@param m Machine
---@param args string its mode and file, such as "records <file>", and extra arguments
---@return string
function M.push(m, args)
  local d = dandori.data()
  return m:succeed(d.pusher .. " " .. args .. " " .. d.args)
end

---s quoted for a POSIX shell.
---@param s string
---@return string
function M.quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

return M
