-- dandori's system test library (ADR 0007): what a test calls, written over the driver's
-- primitives (machine, machines, log, sleep, now, and Machine:name, start, stop, execute).
-- Errors are raised at level 2: they point at the test script's line.

---@class Machine
---@field name fun(self: Machine): string The machine's name.
---@field start fun(self: Machine) Boots the machine; starting it again does nothing.
---@field stop fun(self: Machine) Stops the machine.
---@field execute fun(self: Machine, command: string): integer, string Runs a shell command as root: exit status, output.
Machine = Machine

---@class WaitOptions
---@field timeout? number Seconds before giving up (default 300).

local default_timeout = 300

---@param opts WaitOptions?
---@return number
local function timeout_of(opts)
  return opts and opts.timeout or default_timeout
end

---Retries command until done(status) or the timeout. Returns the last output, or nil and it.
---@param m Machine
---@param command string
---@param timeout number
---@param done fun(status: integer): boolean
---@return string? output
---@return string last
local function retry(m, command, timeout, done)
  local deadline = now() + timeout
  while true do
    local status, out = m:execute(command)
    if done(status) then
      return out, out
    end
    if now() > deadline then
      return nil, out
    end
    sleep(1)
  end
end

---Runs command and fails the test unless it succeeds.
---@param command string
---@return string output
function Machine:succeed(command)
  local status, out = self:execute(command)
  if status ~= 0 then
    error(string.format("%s: %s failed (status %d):\n%s", self:name(), command, status, out), 2)
  end
  return out
end

---Runs command and fails the test unless it fails.
---@param command string
---@return string output
function Machine:fail(command)
  local status, out = self:execute(command)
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

---@param s string
---@return string
local function quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

---Waits until a systemd unit is active; fails at once if it failed.
---@param unit string
---@param opts WaitOptions?
function Machine:wait_for_unit(unit, opts)
  local timeout = timeout_of(opts)
  local deadline = now() + timeout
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
    if now() > deadline then
      error(string.format("%s: unit %s not active within %gs (state %q)", self:name(), unit, timeout, state), 2)
    end
    sleep(1)
  end
end

---Boots every machine.
function start_all()
  for _, name in ipairs(machines()) do
    machine(name):start()
  end
end
