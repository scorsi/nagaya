---@meta dandori.core
-- The Go primitives of dandori-driver, for LuaLS: never loaded, the driver provides the module.
-- Scripts require `dandori`, which builds on these.

---A test machine, a NixOS system booted as a systemd-nspawn container.
---@class Machine
local Machine = {}

---The machine's name, as the machines file declares it.
---@return string
function Machine:name() end

---Boots the machine; starting it again does nothing.
function Machine:start() end

---Stops the machine.
function Machine:stop() end

---Runs a shell command in the machine, as root; past opts.timeout seconds it is killed and the
---test fails.
---@param command string
---@param opts? { timeout?: number }
---@return integer status the command's exit status
---@return string output its stdout (stderr goes to the build log; add `2>&1` to capture it)
function Machine:execute(command, opts) end

---@class dandori.core
local core = {}

---The methods of every machine, which `dandori` extends.
core.Machine = Machine

---The machine of this name; an error if the test has none.
---@param name string
---@return Machine
function core.machine(name) end

---The test's machine names, sorted.
---@return string[]
function core.machines() end

---Writes a line to the test's log.
---@param message string
function core.log(message) end

---@param seconds number
function core.sleep(seconds) end

---Seconds since the test started.
---@return number
function core.now() end

---The directory of the test script, where its data files are.
---@return string
function core.script_dir() end

return core
