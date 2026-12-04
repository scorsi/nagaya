-- v0.6 acceptance, ported from nix/tests/reload.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")
local json = require("dandori.json")

local check, trim = dandori.check, dandori.trim
local keys = common.keys()
local B, C = keys.b.public, keys.stranger.public
local A4, B4, C4 = "10.77.0.1", "10.77.0.2", "10.77.0.3"
local B6, C6 = "fd77::2", "fd77::3"
local NODE = "kekkai-node.service"
local SYSTEM = dandori.data().system
-- Spec §3: the initiator rekeys a session this old (§8.6), the responder later. A receiver
-- index is compared across at most WINDOW seconds, snapshot and final queries included, on a
-- `current` session young enough that no rekey can replace it meanwhile (spec §4.1: a later
-- rekey is not the reload).
local REKEY_AFTER_TIME, WINDOW = 120, 60

local a, b, c = dandori.machine("a"), dandori.machine("b"), dandori.machine("c")

---Switches to a specialisation; the units switch-to-configuration reloaded, restarted or stopped.
---@param m Machine
---@param spec string
---@return table<string, string[]> acted by verb: reloading, restarting, stopping
local function switch(m, spec)
  local out = m:succeed(string.format("%s/specialisation/%s/bin/switch-to-configuration test 2>&1",
    SYSTEM[m:name()], spec))
  local acted = {}
  for line in out:gmatch("[^\n]+") do
    for _, verb in ipairs({ "reloading", "restarting", "stopping" }) do
      local units = line:match("^" .. verb .. " the following units: (.*)$")
      if units then
        acted[verb] = {}
        for u in units:gmatch("[^, ]+") do
          table.insert(acted[verb], u)
        end
      end
    end
  end
  return acted
end

---@param list string[]?
---@param unit string
---@return boolean
local function has(list, unit)
  for _, u in ipairs(list or {}) do
    if u == unit then
      return true
    end
  end
  return false
end

---@param acted table<string, string[]>
---@param unit string
local function reloaded_only(acted, unit)
  local details = string.format("reloading: %s\nrestarting: %s\nstopping: %s",
    table.concat(acted.reloading or {}, ", "), table.concat(acted.restarting or {}, ", "),
    table.concat(acted.stopping or {}, ", "))
  check(has(acted.reloading, unit) and not has(acted.restarting, unit) and not has(acted.stopping, unit),
    unit .. " reloaded only", details)
end

---MainPID and the automatic restart counter.
---@param m Machine
---@param unit string
---@return string
local function process(m, unit)
  return trim(m:succeed("systemctl show -P MainPID,NRestarts " .. unit))
end

---@param m Machine
---@param unit string
---@param event string
---@param count integer
local function wait_event(m, unit, event, count)
  m:wait_until_succeeds(string.format(
    "[ $(journalctl _SYSTEMD_UNIT=%s -o cat | grep -c '\"event\":\"%s\"') -ge %d ]", unit, event, count),
    { timeout = 30 })
end

---The machine's wall clock, the one status timestamps are in.
---@param m Machine
---@return number
local function clock(m)
  return tonumber(trim(m:succeed("date +%s.%N"))) or 0
end

---@param m Machine
---@param t string an RFC 3339 timestamp
---@return number
local function seconds(m, t)
  return tonumber(trim(m:succeed("date -d '" .. t .. "' +%s.%N"))) or 0
end

---The receiver index of each key of `addresses` (key: overlay address) and the end of the
---comparison window, once each `current` session, the confirmed one the index names
---(`session_created`; `last_handshake` can be a newer unconfirmed `next`), is younger than
---REKEY_AFTER_TIME - WINDOW. Pings (traffic both ways: a pending session is confirmed, an old
---one rekeyed) until it is so. The peer's session of the same handshake is younger (it
---initiated) or the responder's, rekeyed later (§8.6), so neither side rekeys by age before the
---window ends.
---@param m Machine
---@param addresses table<string, string>
---@return { indices: table<string, any>, deadline: number }
local function fresh_indices(m, addresses)
  for _ = 1, 40 do
    for _, ip in pairs(addresses) do
      m:succeed("ping -c 3 -i 1 -W 2 " .. ip .. " >/dev/null")
    end
    local start = clock(m)
    local indices, fresh = {}, true
    for k in pairs(addresses) do
      local p = common.peer(m, k)
      if not p.session_created or start - seconds(m, p.session_created) >= REKEY_AFTER_TIME - WINDOW then
        fresh = false
      end
      indices[k] = p.receiver_index
    end
    if fresh then
      return { indices = indices, deadline = start + WINDOW }
    end
  end
  local _, text = common.status(m)
  error("no fresh sessions:\n" .. text, 2)
end

---@param m Machine
---@param kept { indices: table<string, any>, deadline: number }
local function same_indices(m, kept)
  local now = {}
  for k in pairs(kept.indices) do
    now[k] = common.peer(m, k).receiver_index
  end
  -- After the queries: the whole comparison ran within the window.
  check(clock(m) < kept.deadline, "over " .. WINDOW .. " s: a rekey may have run")
  for k, index in pairs(kept.indices) do
    check(now[k] == index, string.format("receiver index of %s: %s -> %s", k, tostring(index), tostring(now[k])))
  end
end

---@param m Machine
---@return string
local function routes(m)
  return m:succeed("ip route show dev kekkai0") .. m:succeed("ip -6 route show dev kekkai0")
end

---@param m Machine
---@param key string
---@return boolean
local function lists(m, key)
  local status = common.status(m)
  return #common.peers_with_key(status, key) > 0
end

---Handshakes dropped as identity_rejected.
---@param m Machine
---@return number
local function rejected(m)
  local text = m:succeed("curl -sf http://127.0.0.1:9480/metrics")
  local prefix = 'kekkai_dropped_packets_total{reason="identity_rejected"} '
  local sum = 0
  for line in text:gmatch("[^\n]+") do
    if line:sub(1, #prefix) == prefix then
      sum = sum + (tonumber(line:sub(#prefix + 1)) or 0)
    end
  end
  return sum
end

common.boot(a, b, c)
for _, m in ipairs({ a, b, c }) do
  m:wait_for_unit(NODE)
end
c:wait_for_unit("kekkai-lighthouse.service")
c:wait_for_unit("kekkai-relay.service")

dandori.log("before: a and b talk, a refuses c")
a:wait_until_succeeds("ping -c 1 -W 1 " .. B4, { timeout = 60 })
c:fail("ping -c 3 -W 1 " .. A4)
check(not lists(a, C), "a lists no c")

dandori.log("adding a peer reloads: it becomes reachable, b keeps its session")
local before = process(a, NODE)
local kept = fresh_indices(a, { [B] = B4 })
reloaded_only(switch(a, "added"), NODE)
wait_event(a, NODE, "reloaded", 1)
same_indices(a, kept)
a:succeed("ping -c 2 -W 2 " .. B4)
same_indices(a, kept)
c:wait_until_succeeds("ping -c 1 -W 1 " .. A4, { timeout = 60 })
a:succeed("ping -c 2 -W 2 " .. C6)
check(a:succeed("ip route show dev kekkai0"):find(C4, 1, true), "a routes c's IPv4 address")
check(a:succeed("ip -6 route show dev kekkai0"):find(C6, 1, true), "a routes c's IPv6 address")
check(process(a, NODE) == before, "a's node reloaded, not restarted: " .. before .. " -> " .. process(a, NODE))

dandori.log("an invalid file is refused and changes nothing")
before = process(a, NODE)
kept = fresh_indices(a, { [B] = B4, [C] = C4 })
local installed = routes(a)
reloaded_only(switch(a, "invalid"), NODE)
wait_event(a, NODE, "reload-failed", 1)
local status, text = common.status(a)
local names = {}
for _, p in ipairs(status.peers) do
  names[#names + 1] = p.name
end
table.sort(names)
check(table.concat(names, ",") == "b,c", "a still lists b and c", text)
same_indices(a, kept)
check(routes(a) == installed, "a's routes unchanged", routes(a))
a:succeed("ping -c 2 -W 2 " .. C4)
check(process(a, NODE) == before, "a's node not restarted")

dandori.log("removing a peer reloads: its handshakes are refused, c keeps its session")
before = process(a, NODE)
kept = fresh_indices(a, { [C] = C4 })
local refused = rejected(a)
reloaded_only(switch(a, "removed"), NODE)
wait_event(a, NODE, "reloaded", 2)
check(not lists(a, B), "a lists no b")
check(not a:succeed("ip route show dev kekkai0"):find(B4, 1, true), "a no longer routes b's IPv4 address")
check(not a:succeed("ip -6 route show dev kekkai0"):find(B6, 1, true), "a no longer routes b's IPv6 address")
same_indices(a, kept)
-- b still holds its session: past the 15 s "new handshake" timer it initiates again, and a
-- drops its message 1 (spec §7.6 identity).
b:succeed("timeout 60 ping -i 1 " .. A4 .. " >/dev/null 2>&1 &")
a:wait_until_succeeds(string.format(
  [=[[ $(curl -sf http://127.0.0.1:9480/metrics | grep -F 'reason="identity_rejected"' | cut -d' ' -f2) -gt %d ]]=],
  refused), { timeout = 60 })
b:fail("ping -c 3 -W 1 " .. A4)
check(process(a, NODE) == before, "a's node not restarted")

dandori.log("lighthouse and relay reload their peer lists")
local units = { "kekkai-lighthouse.service", "kekkai-relay.service" }
local units_before = {}
for i, u in ipairs(units) do
  units_before[i] = process(c, u)
end
local node_before = process(c, NODE)
local acted = switch(c, "added")
for i, u in ipairs(units) do
  reloaded_only(acted, u)
  wait_event(c, u, "reloaded", 1)
  local lines = c:succeed("journalctl _SYSTEMD_UNIT=" .. u .. [[ -o cat | grep -F '"event":"reloaded"']])
  local last
  for line in lines:gmatch("[^\n]+") do
    last = line
  end
  local event = json.decode(last)
  check(event.peers == 2 and event.added == 1 and event.removed == 0, u .. " reloaded 2 peers, 1 added", last)
  check(process(c, u) == units_before[i], u .. " not restarted")
end
check(process(c, NODE) == node_before, "c's node file did not change")

dandori.log("a restart-only section restarts the node")
before = process(a, NODE)
switch(a, "port")
a:wait_for_unit(NODE)
local pid_before = before:match("^(%S+)")
local pid_after = process(a, NODE):match("^(%S+)")
check(pid_after ~= pid_before, "a's node restarted: " .. pid_before .. " -> " .. pid_after)
a:wait_until_succeeds("ss -uln | grep -q ':4803 '")
