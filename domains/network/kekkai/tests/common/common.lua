-- Helpers kekkai's system tests share: `require("common")` from any test's script.
local dandori = require("dandori")
local json = require("dandori.json")

local M = {}

-- The lighthouse's and the relay's control sockets.
M.LIGHTHOUSE_SOCKET = "/run/kekkai-lighthouse/control.sock"
M.RELAY_SOCKET = "/run/kekkai-relay/control.sock"

---@class Key
---@field private string
---@field public string

local keys

---The node keys of every test (keys.json): public test vectors, by role.
---@return table<string, Key>
function M.keys()
  if not keys then
    keys = json.decode(dandori.read("../common/keys.json"))
  end
  return keys
end

---Boots machines one after the other, each up to multi-user.target.
---@param ... Machine
function M.boot(...)
  for _, m in ipairs({ ... }) do
    m:start()
    m:wait_for_unit("multi-user.target")
  end
end

---@class StatusOptions
---@field user? string runs the command as this user (runuser), root by default
---@field socket? string the control socket, the node's by default

---`kekkai status --json` on a machine, decoded, and its raw text for failure messages.
---@param m Machine
---@param opts? StatusOptions
---@return table status
---@return string text
function M.status(m, opts)
  opts = opts or {}
  local cmd = "kekkai status --json"
  if opts.socket then
    cmd = cmd .. " --socket " .. opts.socket
  end
  if opts.user then
    cmd = "runuser -u " .. opts.user .. " -- " .. cmd
  end
  local text = m:succeed(cmd)
  return json.decode(text), text
end

---The peers of a status with this public key.
---@param status table
---@param key string
---@return table[]
function M.peers_with_key(status, key)
  local found = {}
  for _, p in ipairs(status.peers or {}) do
    if p.public_key == key then
      found[#found + 1] = p
    end
  end
  return found
end

---The one peer of a machine's status with this key; fails the test unless there is exactly one.
---@param m Machine
---@param key string
---@return table peer
---@return string text the whole status, for failure messages
function M.peer(m, key)
  local status, text = M.status(m)
  local found = M.peers_with_key(status, key)
  if #found ~= 1 then
    error(string.format("%s lists %d peers with key %s:\n%s", m:name(), #found, key, text), 2)
  end
  return found[1], text
end

---A shell check on the node's status of peer `key`, for wait_until_succeeds: jq -e over it.
---@param key string
---@param condition string a jq expression on the peer
---@return string
function M.jq_peer(key, condition)
  return string.format([[kekkai status --json | jq -e '.peers[] | select(.public_key == "%s") | %s']], key, condition)
end

---A unit's journal passes nisshi's log schema v1 and its exposition masu's convention (ADR 0019).
---The machine has both validators (the test's deps //domains/observability/nisshi/nisshi and //domains/observability/masu/masu). An empty
---journal passes: the caller first checks the events it expects are there.
---@param m Machine
---@param unit string the systemd unit, such as "kekkai-node"
---@param metrics string the exposition's URL
function M.validate(m, unit, metrics)
  m:succeed("journalctl _SYSTEMD_UNIT=" .. unit .. ".service -o cat | nisshi validate --logs")
  m:succeed("masu validate --metrics " .. metrics)
end

return M
