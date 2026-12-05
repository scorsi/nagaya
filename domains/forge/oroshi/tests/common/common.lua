-- Helpers oroshi's system tests share: `require("common")` from any test's script.
local dandori = require("dandori")
local json = require("dandori.json")

local M = {}

---A string as one shell word.
---@param s string
---@return string
function M.quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

---The hash part of a store path, the name of its narinfo.
---@param path string
---@return string
function M.store_hash(path)
  return (path:gsub("^/nix/store/", ""):match("^([^-]+)-"))
end

---The lines of s, without empty ones.
---@param s string
---@return string[]
function M.lines(s)
  local out = {}
  for line in s:gmatch("[^\n]+") do
    out[#out + 1] = line
  end
  return out
end

---A unit's journal as the service wrote it, without systemd's own lines.
---@param unit string such as "oroshi.service"
---@return string
function M.journal(unit)
  return "journalctl _SYSTEMD_UNIT=" .. unit .. " -o cat --no-pager"
end

---A unit's log events, decoded (every line is a JSON object).
---@param m Machine
---@param unit string
---@return table[]
function M.events(m, unit)
  m:succeed("journalctl --sync")
  local out = {}
  for _, line in ipairs(M.lines(m:succeed(M.journal(unit)))) do
    out[#out + 1] = json.decode(line)
  end
  return out
end

---The set of event names of a unit.
---@param m Machine
---@param unit string
---@return table<string, boolean>
function M.event_names(m, unit)
  local names = {}
  for _, e in ipairs(M.events(m, unit)) do
    names[e.event] = true
  end
  return names
end

---The one sample of series in an exposition; fails the test unless there is exactly one.
---@param m Machine
---@param url string
---@param series string such as 'oroshi_uploads_total{module="nix",result="committed"}'
---@return number
function M.metric(m, url, series)
  local out = m:succeed("curl -fsS " .. url)
  local found = {}
  for _, line in ipairs(M.lines(out)) do
    if line:sub(1, #series + 1) == series .. " " then
      found[#found + 1] = line:sub(#series + 2)
    end
  end
  dandori.check(#found == 1, "one sample of " .. series, out)
  return tonumber(found[1]) --[[@as number]]
end

---The units' journals pass nisshi's log schema and the exposition masu's convention (the
---validators are on the machine's PATH: the test's deps //domains/observability/nisshi/nisshi and //domains/observability/masu/masu).
---@param m Machine
---@param units string[]
---@param metrics string the exposition's URL
function M.validate(m, units, metrics)
  m:succeed("masu validate --metrics " .. metrics)
  m:succeed("journalctl --sync")
  for _, unit in ipairs(units) do
    m:succeed("set -o pipefail; " .. M.journal(unit) .. " | nisshi validate --logs")
  end
end

---Waits until something listens on port (on address, any by default).
---@param m Machine
---@param port integer
---@param address? string
function M.wait_for_port(m, port, address)
  m:wait_until_succeeds(string.format("ss -Hltn 'sport = :%d' | grep -q '%s:%d'", port, address or "", port))
end

---The HTTP status of a request: curl's arguments, its output discarded.
---@param m Machine
---@param args string
---@return string
function M.code(m, args)
  return dandori.trim(m:succeed("curl -sS -o /dev/null -w '%{http_code}' " .. args))
end

return M
