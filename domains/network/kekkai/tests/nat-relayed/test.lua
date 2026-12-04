-- v0.5 acceptance, ported from nix/tests/nat-relayed.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local keys = common.keys()
local RELAY = keys.relay.public
local A4, B4 = "10.77.0.1", "10.77.0.2"
local LIGHTHOUSE_IP = "192.0.2.10"
local STRANGER_PORT = 4809
-- "kekkai pattern!!": ping fills its 64-byte payload with it after the timestamp.
local PATTERN = "6b656b6b6169207061747465726e2121"
local JOURNAL = "journalctl _SYSTEMD_UNIT=%s.service -o cat"

local lighthouse = dandori.machine("lighthouse")
local routera, routerb = dandori.machine("routera"), dandori.machine("routerb")
local a, b = dandori.machine("a"), dandori.machine("b")

---Starts a tcpdump capture on m, returning once it listens.
---@param m Machine
---@param iface string
---@param filter string
---@param path string
local function capture(m, iface, filter, path)
  m:succeed(string.format("tcpdump -Z root -n -U -i %s -w %s %s >/tmp/tcpdump.log 2>&1 &", iface, path, filter))
  m:wait_until_succeeds("grep -q listening /tmp/tcpdump.log")
end

---@param m Machine
local function stop_capture(m)
  m:succeed("pkill -INT tcpdump")
  m:wait_until_fails("pgrep tcpdump")
end

---Whether the capture file holds the pattern twice in a row, as plain bytes.
---@param m Machine
---@param path string
---@return boolean
local function holds_pattern(m, path)
  local status = m:execute(string.format("od -An -tx1 -v %s | tr -d ' \\n' | grep -q %s%s", path, PATTERN, PATTERN))
  return status == 0
end

---Packets the relay forwarded, by sender name.
---@return table<string, number>
local function forwarded()
  local status = common.status(lighthouse, { socket = common.RELAY_SOCKET })
  local counts = {}
  for _, s in ipairs(status.senders) do
    counts[s.name] = tonumber(s.forwarded_packets or "0")
  end
  return counts
end

common.boot(lighthouse, routera, routerb, a, b)
lighthouse:wait_for_unit("kekkai-lighthouse.service")
lighthouse:wait_for_unit("kekkai-relay.service")
for _, m in ipairs({ a, b, routera }) do
  m:wait_for_unit("kekkai-node.service")
end

dandori.log("config check accepts the relay module's file")
local out = lighthouse:succeed("kekkai-relay config check --config /etc/kekkai/relay.toml 2>&1")
check(out:match(": ok%s*$"), "relay config check", out)
for _, m in ipairs({ a, b }) do
  m:succeed("kekkai-node config check --config /etc/kekkai/node.toml")
  m:succeed([[grep -q '^\[\[relays\]\]' /etc/kekkai/node.toml]])
end

dandori.log("both nodes hold a session with the lighthouse and the relay")
for _, m in ipairs({ a, b }) do
  m:wait_until_succeeds([[kekkai status --json | jq -e '.lighthouses[0].state == "SESSION_STATE_CONNECTED"]]
    .. [[ and .relays[0].state == "SESSION_STATE_CONNECTED"']], { timeout = 60 })
end
lighthouse:wait_until_succeeds("kekkai status --json --socket " .. common.LIGHTHOUSE_SOCKET
  .. [[ | jq -e '[.registrations[].name] | sort == ["a", "b"]']], { timeout = 60 })

dandori.log("within 10 s both report path = relayed with the relay's key")
a:succeed("ping -c 40 -i 0.5 -W 1 " .. B4 .. " >/tmp/ping.log 2>&1 &")
local relayed = string.format([[.path == "PATH_RELAYED" and .relay_public_key == "%s"]], RELAY)
a:wait_until_succeeds(common.jq_peer(keys.b.public, relayed), { timeout = 10 })
b:wait_until_succeeds(common.jq_peer(keys.a.public, relayed), { timeout = 10 })
out = b:succeed("ping -c 3 -W 2 " .. A4)
check(out:find(" 0% packet loss", 1, true), "b pings a through the relay", out)
for _, case in ipairs({ { a, keys.b.public }, { b, keys.a.public } }) do
  local p, text = common.peer(case[1], case[2])
  -- §12.4: what arrived through the relay never set an endpoint.
  check((p.endpoint or "") == "", "no endpoint from the relay", text)
  check(p.last_direct_path_failure == "DIRECT_PATH_FAILURE_TIMEOUT", "the direct path timed out", text)
end

dandori.log("the relay host never sees the plaintext")
capture(lighthouse, "eth1", "udp port 4801", "/tmp/relay.pcap")
capture(a, "kekkai0", "icmp", "/tmp/tunnel.pcap")
out = a:succeed(string.format("ping -c 5 -i 0.3 -W 2 -s 64 -p %s %s", PATTERN, B4))
check(out:find(" 0% packet loss", 1, true), "patterned ping", out)
stop_capture(lighthouse)
stop_capture(a)
local relayed_packets = tonumber(trim(lighthouse:succeed("tcpdump -n -r /tmp/relay.pcap 2>/dev/null | wc -l")))
check(relayed_packets >= 20, relayed_packets .. " packets through the relay")
check(holds_pattern(a, "/tmp/tunnel.pcap"), "the pattern is in the tunnel")
check(not holds_pattern(lighthouse, "/tmp/relay.pcap"), "the relay saw plaintext")

dandori.log("the relay's status shows per-sender counters growing")
local before = forwarded()
a:succeed("ping -c 3 -W 2 " .. B4)
local after = forwarded()
check(after.a > before.a and after.b > before.b,
  string.format("forwarded a %d -> %d, b %d -> %d", before.a, after.a, before.b, after.b))
local relay_status, text = common.status(lighthouse, { socket = common.RELAY_SOCKET })
for _, s in ipairs(relay_status.senders) do
  check(s.connected, "every sender connected", text)
  check(s.dropped_rate_limited == nil, "no sender rate-limited", text)
end

dandori.log("silence: an unlisted key gets nothing from the relay")
capture(routera, "eth1", "udp port 4801", "/tmp/silence.pcap")
-- Past REKEY_TIMEOUT: message 1 went out at least twice.
dandori.sleep(12)
stop_capture(routera)
local sent = routera:succeed(string.format(
  "tcpdump -n -r /tmp/silence.pcap 'src host 192.0.2.1 and src port %d and dst host %s' 2>/dev/null",
  STRANGER_PORT, LIGHTHOUSE_IP))
check(select(2, sent:gsub("\n", "")) >= 2, "the stranger's message 1 sent at least twice", sent)
local replies = routera:succeed(string.format(
  "tcpdump -n -r /tmp/silence.pcap 'src host %s and dst host 192.0.2.1 and dst port %d' 2>/dev/null",
  LIGHTHOUSE_IP, STRANGER_PORT))
check(trim(replies) == "", "no reply to the stranger", replies)
local stranger_status
stranger_status, text = common.status(routera)
check(stranger_status.relays[1].state ~= "SESSION_STATE_CONNECTED", "the stranger has no relay session", text)

dandori.log("events and metrics of the relayed path pass the validators; the relay's journal holds no address")
for _, case in ipairs({ { a, "b" }, { b, "a" } }) do
  local m, other = case[1], case[2]
  m:succeed(JOURNAL:format("kekkai-node")
    .. string.format([[ | grep -F '"event":"path-change","peer":"%s"' | grep -F '"to":"relayed"']], other))
  m:succeed(JOURNAL:format("kekkai-node") .. " | grep -F relay-session-change")
  common.validate(m, "kekkai-node", "http://127.0.0.1:9480/metrics")
  text = m:succeed("curl -sf http://127.0.0.1:9480/metrics")
  check(text:find(string.format('kekkai_peer_path{peer="%s",via="relayed"} 1', other), 1, true),
    "relayed path metric", text)
end
lighthouse:succeed(JOURNAL:format("kekkai-relay") .. [[ | grep -F '"event":"ready"']])
-- Aggregate counters only (ADR 0014, 0031): no address in its journal.
lighthouse:fail(JOURNAL:format("kekkai-relay") .. [[ | grep -E '10\.[12]\.0|192\.0\.2\.[12]:']])
common.validate(lighthouse, "kekkai-relay", "http://127.0.0.1:9482/metrics")
text = lighthouse:succeed("curl -sf http://127.0.0.1:9482/metrics")
check(text:find("kekkai_relay_sessions 2", 1, true), "two relay sessions", text)
check(not text:find("peer=", 1, true), "no peer label", text)
