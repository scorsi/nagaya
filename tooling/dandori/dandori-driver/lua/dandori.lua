-- dandori's system test library (ADR 0007), what a test script requires:
--
--   local dandori = require("dandori")
--   local a = dandori.machine("a")
--
-- Written over the driver's Go primitives (dandori.core). Errors are raised at level 2: they
-- point at the test script's line.

local core = require("dandori.core")

---@class dandori
local M = {}

---@class WaitOptions
---@field timeout? number Seconds before giving up (default 300). Named, so that the same options
---travel from one function to the next as one type: spelled out at each end, the checker reports
---them as different ones (an order-dependent false positive).

local default_timeout = 300

M.machine = core.machine
M.machines = core.machines
M.log = core.log
M.sleep = core.sleep
M.now = core.now

---Reads a file next to the test script, such as its data.
---@param name string
---@return string
function M.read(name)
  local path = core.script_dir() .. "/" .. name
  local f, err = io.open(path, "r")
  if not f then
    error(string.format("read %s: %s", name, err), 2)
  end
  local text = f:read("*a")
  f:close()
  return text
end

---Fails the test with message unless ok, with details (a command's output) after it.
---@param ok any
---@param message string
---@param details string?
function M.check(ok, message, details)
  if not ok then
    error(message .. (details and (":\n" .. details) or ""), 2)
  end
end

local data

---The test's data: what its `data` file (system_test) computed from the machines'
---configurations, such as their systems' store paths. Decoded once.
---@return table
function M.data()
  if data == nil then
    local path = os.getenv("DANDORI_DATA")
    if not path then
      error("this test has no data file (system_test's data)", 2)
    end
    local f = assert(io.open(path, "r"))
    data = require("dandori.json").decode(f:read("*a"))
    f:close()
  end
  return data
end

---s without its leading and trailing whitespace.
---@param s string
---@return string
function M.trim(s)
  return (s:match("^%s*(.-)%s*$"))
end

---Calls f, every second, until it returns true; fails the test past the timeout.
---@param f fun(): boolean
---@param what string what f waits for, for the failure message
---@param opts? WaitOptions
function M.retry(f, what, opts)
  local timeout = opts and opts.timeout or default_timeout
  local deadline = core.now() + timeout
  while not f() do
    if core.now() > deadline then
      error(string.format("%s: not within %gs", what, timeout), 2)
    end
    core.sleep(1)
  end
end

---Boots every machine.
function M.start_all()
  for _, name in ipairs(core.machines()) do
    core.machine(name):start()
  end
end

-- The methods below extend the class core.lua declares.
---@class Machine
local Machine = core.Machine

---@param opts WaitOptions?
---@return number
local function timeout_of(opts)
  return opts and opts.timeout or default_timeout
end

---Retries command until done(status) or the timeout.
---@param m Machine
---@param command string
---@param timeout number
---@param done fun(status: integer): boolean
---@return string? output nil on timeout
---@return string last the last output
local function retry(m, command, timeout, done)
  local deadline = core.now() + timeout
  while true do
    local status, out = m:execute(command)
    if done(status) then
      return out, out
    end
    if core.now() > deadline then
      return nil, out
    end
    core.sleep(1)
  end
end

---@param s string
---@return string
local function quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

---Runs command and fails the test unless it succeeds.
---@param command string
---@param opts? WaitOptions kills the command and fails the test past timeout seconds
---@return string output
function Machine:succeed(command, opts)
  local status, out = self:execute(command, opts)
  if status ~= 0 then
    error(string.format("%s: %s failed (status %d):\n%s", self:name(), command, status, out), 2)
  end
  return out
end

---Runs command and fails the test unless it fails.
---@param command string
---@param opts? WaitOptions kills the command and fails the test past timeout seconds
---@return string output
function Machine:fail(command, opts)
  local status, out = self:execute(command, opts)
  if status == 0 then
    error(string.format("%s: %s succeeded, expected a failure:\n%s", self:name(), command, out), 2)
  end
  return out
end

---Retries command, every second, until it succeeds.
---@param command string
---@param opts WaitOptions?
---@return string output
function Machine:wait_until_succeeds(command, opts)
  local timeout = timeout_of(opts)
  local out, last = retry(self, command, timeout, function(s) return s == 0 end)
  if not out then
    error(string.format("%s: %s did not succeed within %gs; last output:\n%s", self:name(), command, timeout, last), 2)
  end
  return out
end

---Retries command, every second, until it fails.
---@param command string
---@param opts WaitOptions?
---@return string output
function Machine:wait_until_fails(command, opts)
  local timeout = timeout_of(opts)
  local out, last = retry(self, command, timeout, function(s) return s ~= 0 end)
  if not out then
    error(string.format("%s: %s did not fail within %gs; last output:\n%s", self:name(), command, timeout, last), 2)
  end
  return out
end

---Waits until a systemd unit is active; fails at once if it failed.
---@param unit string
---@param opts WaitOptions?
function Machine:wait_for_unit(unit, opts)
  local timeout = timeout_of(opts)
  local deadline = core.now() + timeout
  while true do
    local _, out = self:execute("systemctl show --property=ActiveState --value " .. quote(unit))
    local state = out:match("^%s*(.-)%s*$")
    if state == "active" then
      return
    end
    if state == "failed" then
      local _, details = self:execute("systemctl status --no-pager " .. quote(unit))
      error(string.format("%s: unit %s failed:\n%s", self:name(), unit, details), 2)
    end
    if core.now() > deadline then
      error(string.format("%s: unit %s not active within %gs (state %q)", self:name(), unit, timeout, state), 2)
    end
    core.sleep(1)
  end
end

return M
