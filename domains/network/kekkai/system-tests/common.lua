-- Helpers kekkai's system tests share: `require("common")` from any test's script.
local json = require("dandori.json")

local M = {}

---`kekkai status --json` on a machine, decoded, and its raw text for failure messages.
---@param m Machine
---@param user? string runs it as this user (runuser), root by default
---@return table status
---@return string text
function M.status(m, user)
  local cmd = "kekkai status --json"
  if user then
    cmd = "runuser -u " .. user .. " -- " .. cmd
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
