-- Helpers kekkai's system tests share: `require("common")` from any test's script.
local dandori = require("dandori")
local json = require("dandori.json")

local M = {}

---@class Key
---@field private string
---@field public string

local keys

---The node keys of every test (keys.json): public test vectors, by role.
---@return table<string, Key>
function M.keys()
  if not keys then
    keys = json.decode(dandori.read("../keys.json"))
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

return M
