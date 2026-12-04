-- Helpers of nisshi's system tests: `require("common")`.
local dandori = require("dandori")

local M = {}

M.ROOT = "/var/lib/nisshi"
M.URL = "https://127.0.0.1:9473"
M.FIXTURES = "/etc/nisshi-fixtures"
-- node.nix's tokens.
M.READER = "reader-token"
M.NODE_A = "node-a-token"

---Waits until the store listens.
---@param m Machine
function M.wait_listening(m)
  m:wait_until_succeeds("ss -ltn | grep -q '127.0.0.1:9473 '")
end

---Boots the machine and waits for the store.
---@return Machine
function M.start()
  local m = dandori.machine("machine")
  dandori.start_all()
  m:wait_for_unit("nisshi.service")
  M.wait_listening(m)
  return m
end

---The HTTP code of a status request with these curl arguments (headers).
---@param m Machine
---@param args string
---@return string
function M.status_code(m, args)
  return dandori.trim(m:succeed("store-curl -o /dev/null -w '%{http_code}' " .. args .. " " .. M.URL .. "/v1/status"))
end

---The store's status, read with the reader token.
---@param m Machine
---@return string
function M.status(m)
  return m:succeed("store-curl -H 'Authorization: Bearer " .. M.READER .. "' " .. M.URL .. "/v1/status")
end

---Checks after a run: integrity, every file a valid zstd stream, the open day readable with jq,
---the service's own journal in the log schema, its memory limits.
---@param m Machine
function M.common_checks(m)
  m:succeed("nisshi verify " .. M.ROOT)
  m:succeed("for f in " .. M.ROOT .. "/*/*.ndjson.zst; do zstd -t $f; done")
  m:succeed("zstdcat " .. M.ROOT .. "/node-a/*.ndjson.zst | jq -c .ts >/dev/null")
  m:succeed("journalctl _SYSTEMD_UNIT=nisshi.service -o cat | nisshi validate --logs")
  local max = dandori.trim(m:succeed("systemctl show -P MemoryMax nisshi"))
  dandori.check(max == tostring(128 * 1024 * 1024), "MemoryMax", max)
  m:succeed("systemctl show -P Environment nisshi | grep -q GOMEMLIMIT=64MiB")
end

return M
