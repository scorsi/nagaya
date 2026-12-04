-- v0.4 acceptance, ported from nix/tests/roaming.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local keys = common.keys()
local A, B = keys.a.public, keys.b.public
local A4, B4 = "10.77.0.1", "10.77.0.2"

local lighthouse, home, away = dandori.machine("lighthouse"), dandori.machine("home"), dandori.machine("away")
local a, b = dandori.machine("a"), dandori.machine("b")

common.boot(lighthouse, home, away, a, b)
lighthouse:wait_for_unit("kekkai-lighthouse.service")
for _, m in ipairs({ a, b }) do
  m:wait_for_unit("kekkai-node.service")
end
lighthouse:wait_until_succeeds("kekkai status --json --socket " .. common.LIGHTHOUSE_SOCKET
  .. [[ | jq -e '[.registrations[].name] | sort == ["a", "b"]']], { timeout = 60 })

dandori.log("on a shared LAN, A and B connect through their local endpoints")
a:wait_until_succeeds("ping -c 1 -W 1 " .. B4, { timeout = 60 })
a:wait_until_succeeds(common.jq_peer(B, [[.endpoint == "10.2.0.3:4803"]]), { timeout = 30 })
b:wait_until_succeeds(common.jq_peer(A, [[.endpoint == "10.2.0.2:4802"]]), { timeout = 30 })

dandori.log("A moves behind another NAT: endpoints and traffic recover within 30 s")
-- Worst case: the move lands just after the lighthouse answered a register, so nothing is
-- pending and the next register tick finds it 25 s later (a move before that answer loses it
-- and the 15 s "new handshake" timer finds it first); the handshake through the lighthouse's
-- answer and punch then takes a few round trips. The 30 s bound is checked on A's own clock, in
-- one command: from just before the move to the first instant at which A reports B's new
-- direct endpoint AND a ping to B succeeds. That ping's reply proves B's transition too: B
-- answered A's new NAT address, which an authenticated packet from it sets as B's endpoint
-- (spec §12.4); B's status is checked right after. The command's timeout is only a watchdog.
local a_sees_b = common.jq_peer(B, [[.path == "PATH_DIRECT" and (.endpoint | startswith("192.0.2.1:"))]])
local out = a:succeed("moved=$(date +%s.%N) && ip addr flush dev eth1 && ip link set eth1 down"
  .. " && ip link set eth2 up && ip addr add 10.1.0.2/24 dev eth2"
  .. " && ip route replace default via 10.1.0.1 dev eth2"
  .. " && until " .. a_sees_b .. " >/dev/null && ping -c 1 -W 1 " .. B4 .. " >/dev/null; do sleep 0.2; done"
  .. [[ && echo "$moved $(date +%s.%N)"]], { timeout = 120 })
local moved, recovered = out:match("(%S+)%s+(%S+)")
local took = tonumber(recovered) - tonumber(moved)
check(took > 0 and took < 30, string.format("recovered after %.1f s", took))
b:succeed(common.jq_peer(A, [[.path == "PATH_DIRECT" and (.endpoint | startswith("192.0.2.2:"))]]))
out = b:succeed("ping -c 3 -W 2 " .. A4)
check(out:find(" 0% packet loss", 1, true), "b pings a after the move", out)

dandori.log("A changes its address behind the same NAT: traffic from B resumes within 5 s")
-- v0.6 finding 4: the peer of a node that changes address must be found again at once when it
-- is reachable at its unchanged endpoint. B is behind `home`, which drops datagrams from any
-- port of `away` but the one B sent to: so `away` keeps A's public port, its conntrack table
-- flushed as a NAT that lost the old mapping, and B's pings to that port are dropped by `away`
-- until A itself sends from its new address. Nothing of A's own goes to B for about 15 s (just
-- after A's register and a ping from B: no passive keepalive due, register tick and "new
-- handshake" timer later), except its keepalive on the change of its local endpoints (spec
-- §12.4), sent at the next poll. The daemon is stopped while the address and route change, so
-- that the poll sees only the final state (a keepalive with no route would be lost, ADR 0032).
-- Timers run on while it is stopped: the time is measured from before the stop, and a new
-- handshake (A's "new handshake" timer, a rediscovery), which would also reopen `away`, fails
-- the step: B's session must be the same before and after.
local old = common.peer(b, A).endpoint
check(old == "192.0.2.2:4802", "a's endpoint seen by b before the change: " .. tostring(old))

---Age on B's clock of a timestamp of B's status of A.
---@param field string
---@return number
local function age(field)
  local t = common.peer(b, A)[field]
  local now, stamp = b:succeed("echo $(date +%s.%N) $(date -d '" .. t .. "' +%s.%N)"):match("(%S+)%s+(%S+)")
  return tonumber(now) - tonumber(stamp)
end

-- Let the session of the move settle first: it may still bring a handshake, unrelated to this
-- change (a rediscovery or punch deferred by the REKEY_TIMEOUT pacing, §7.9, §12.5, starts at
-- most 5 s after the last message 1). Quiet once B's last handshake with A is 2 x
-- REKEY_TIMEOUT old: past that deferral and its answer; the 3 s DIRECT_PATH_TIMEOUT window is
-- within it, and the 15 s "new handshake" timer is not armed (B's pings are answered).
dandori.retry(function() return age("last_handshake") > 10 end, "b's last handshake with a 10 s old",
  { timeout = 60 })
lighthouse:wait_until_succeeds("kekkai status --json --socket " .. common.LIGHTHOUSE_SOCKET
  .. [[ | jq -e '.registrations[] | select(.name == "a") | .last_seen | rtrimstr("s") | tonumber < 1']],
  { timeout = 60 })
b:succeed("ping -c 1 -W 1 " .. A4)

-- A new handshake always takes a new receiver index; last_handshake is not compared, it is
-- rebuilt from the monotonic clock at each status call and drifts by nanoseconds.
local function session()
  return common.peer(b, A).receiver_index
end

-- The one handshake left that could land in the window, the 120 s rekey (§8.6), is excluded by
-- this bound: the window (< 5 s) ends before the session is 120 s old.
check(age("session_created") < 120 - 15, "too close to the 120 s rekey")
local before = session()
local start = tonumber(trim(b:succeed("date +%s.%N")))
a:succeed("systemctl kill --signal=SIGSTOP kekkai-node.service"
  .. " && ip addr del 10.1.0.2/24 dev eth2 && ip addr add 10.1.0.3/24 dev eth2"
  .. " && ip route replace default via 10.1.0.1 dev eth2")
away:succeed("conntrack -F")
a:succeed("systemctl kill --signal=SIGCONT kekkai-node.service")
out = b:succeed("until ping -c 1 -W 1 " .. A4 .. " >/dev/null; do :; done; date +%s.%N", { timeout = 60 })
took = tonumber(trim(out)) - start
check(took > 0 and took < 5, string.format("traffic from b resumed after %.1f s", took))
local after = session()
check(after == before, string.format("recovered by a new handshake: %s -> %s", tostring(before), tostring(after)))
b:succeed(common.jq_peer(A, string.format([[.path == "PATH_DIRECT" and .endpoint == "%s"]], old)))
