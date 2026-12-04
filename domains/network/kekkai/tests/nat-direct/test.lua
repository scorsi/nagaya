-- v0.4 acceptance, ported from nix/tests/nat-direct.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local keys = common.keys()
local B4, A4 = "10.77.0.2", "10.77.0.1"
local LIGHTHOUSE_IP = "192.0.2.10"
local STRANGER_PORT = 4809
local JOURNAL = "journalctl _SYSTEMD_UNIT=%s.service -o cat"

local lighthouse = dandori.machine("lighthouse")
local routera, routerb = dandori.machine("routera"), dandori.machine("routerb")
local a, b = dandori.machine("a"), dandori.machine("b")

common.boot(lighthouse, routera, routerb, a, b)
lighthouse:wait_for_unit("kekkai-lighthouse.service")
for _, m in ipairs({ a, b, routera }) do
  m:wait_for_unit("kekkai-node.service")
end

dandori.log("config check accepts the lighthouse module's file")
local out = lighthouse:succeed("kekkai-lighthouse config check --config /etc/kekkai/lighthouse.toml 2>&1")
check(out:match(": ok%s*$"), "lighthouse config check", out)
for _, m in ipairs({ a, b }) do
  m:succeed("kekkai-node config check --config /etc/kekkai/node.toml")
  m:fail("grep -q endpoints /etc/kekkai/node.toml")
end

dandori.log("both nodes hold a session with the lighthouse and are registered")
for _, m in ipairs({ a, b }) do
  m:wait_until_succeeds(
    [[kekkai status --json | jq -e '.lighthouses[0].state == "SESSION_STATE_CONNECTED"']], { timeout = 60 })
end
lighthouse:wait_until_succeeds("kekkai status --json --socket " .. common.LIGHTHOUSE_SOCKET
  .. [[ | jq -e '[.registrations[].name] | sort == ["a", "b"]']], { timeout = 60 })
local status, text = common.status(lighthouse, { socket = common.LIGHTHOUSE_SOCKET })
local observed = {}
for _, r in ipairs(status.registrations) do
  observed[r.name] = r.observed_endpoint
end
check(observed.a:find("192.0.2.1:", 1, true) == 1, "a observed behind its NAT", text)
check(observed.b:find("192.0.2.2:", 1, true) == 1, "b observed behind its NAT", text)

dandori.log("A and B find each other: direct path to the other's NAT address")
a:wait_until_succeeds("ping -c 1 -W 1 " .. B4, { timeout = 60 })
out = b:succeed("ping -c 3 -W 2 " .. A4)
check(out:find(" 0% packet loss", 1, true), "b pings a", out)
for _, case in ipairs({ { a, keys.b.public, "192.0.2.2:" }, { b, keys.a.public, "192.0.2.1:" } }) do
  local p, t = common.peer(case[1], case[2])
  check(p.path == "PATH_DIRECT", "direct path", t)
  check(p.endpoint:find(case[3], 1, true) == 1, "endpoint at the other's NAT", t)
end

dandori.log("silence: an unlisted key gets nothing from the lighthouse")
routera:succeed("tcpdump -Z root -n -U -i eth1 -w /tmp/silence.pcap udp port 4800 >/tmp/tcpdump.log 2>&1 &")
routera:wait_until_succeeds("grep -q listening /tmp/tcpdump.log")
-- Past REKEY_TIMEOUT: message 1 went out at least twice.
dandori.sleep(12)
routera:succeed("pkill -INT tcpdump")
routera:wait_until_fails("pgrep tcpdump")
local sent = routera:succeed(string.format(
  "tcpdump -n -r /tmp/silence.pcap 'src host 192.0.2.1 and src port %d and dst host %s' 2>/dev/null",
  STRANGER_PORT, LIGHTHOUSE_IP))
check(select(2, sent:gsub("\n", "")) >= 2, "the stranger's message 1 sent at least twice", sent)
local replies = routera:succeed(string.format(
  "tcpdump -n -r /tmp/silence.pcap 'src host %s and dst host 192.0.2.1 and dst port %d' 2>/dev/null",
  LIGHTHOUSE_IP, STRANGER_PORT))
check(trim(replies) == "", "no reply to the stranger", replies)
status, text = common.status(routera)
check(status.lighthouses[1].state ~= "SESSION_STATE_CONNECTED", "the stranger has no lighthouse session", text)

dandori.log("events; logs and metrics pass the validators; the lighthouse's hold no node")
for _, case in ipairs({ { a, "b" }, { b, "a" } }) do
  case[1]:wait_until_succeeds(JOURNAL:format("kekkai-node")
    .. string.format([[ | grep -F '"event":"handshake-completed","peer":"%s"']], case[2]))
end
lighthouse:succeed(JOURNAL:format("kekkai-lighthouse") .. [[ | grep -F '"event":"ready"']])
-- Aggregate counters only (ADR 0012): no node name, no address in its journal.
lighthouse:fail(JOURNAL:format("kekkai-lighthouse") .. [[ | grep -E '10\.[12]\.0|192\.0\.2\.[12]:']])
for _, m in ipairs({ a, b }) do
  common.validate(m, "kekkai-node", "http://127.0.0.1:9480/metrics")
end
common.validate(lighthouse, "kekkai-lighthouse", "http://127.0.0.1:9481/metrics")
text = lighthouse:succeed("curl -sf http://127.0.0.1:9481/metrics")
check(text:find("kekkai_lighthouse_registrations 2", 1, true), "two registrations", text)
check(not text:find("peer=", 1, true), "no peer label", text)

dandori.log("stopping the lighthouse does not break the A-B session")
lighthouse:succeed("systemctl stop kekkai-lighthouse.service")
-- The lighthouse session ends at REJECT_AFTER_TIME (180 s) at the latest.
a:wait_until_succeeds(
  [[kekkai status --json | jq -e '.lighthouses[0].state != "SESSION_STATE_CONNECTED"']], { timeout = 240 })
for _, case in ipairs({ { a, B4 }, { b, A4 } }) do
  out = case[1]:succeed("ping -c 3 -W 2 " .. case[2])
  check(out:find(" 0% packet loss", 1, true), "ping after the lighthouse's stop", out)
end
local p, t = common.peer(a, keys.b.public)
check(p.path == "PATH_DIRECT", "still direct", t)
