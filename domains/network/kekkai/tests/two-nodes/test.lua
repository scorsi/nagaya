-- v0.2 acceptance, ported from nix/tests/two-nodes.nix: see machines.nix.
local dandori = require("dandori")
local json = require("dandori.json")
local common = require("common")

local check = dandori.check
local data = json.decode(dandori.read("data.json"))
local keys = common.keys()
local function underlay(n) return "192.168.1." .. data.number[n] end
local function overlay4(n) return "10.77.0." .. data.number[n] end
local function overlay6(n) return "fd77::" .. data.number[n] end

local a, b, stranger = dandori.machine("a"), dandori.machine("b"), dandori.machine("stranger")

dandori.start_all()
for _, m in ipairs({ a, b, stranger }) do
  -- Type=notify: the unit is active only once the daemon sent READY=1.
  m:wait_for_unit("kekkai-node.service")
end

dandori.log("config check accepts the module's file and refuses an inline secret")
local out = a:succeed("kekkai-node config check --config /etc/kekkai/node.toml 2>&1")
check(out:match(": ok%s*$"), "config check", out)
a:succeed(string.format(
  [[printf '[node]\nprivate_key = "%s"\naddresses = ["10.77.0.1/32"]\n' > /tmp/inline.toml]],
  keys.a.private))
out = a:fail("kekkai-node config check --config /tmp/inline.toml 2>&1")
check(out:find("inline secret", 1, true), "inline secret refused", out)

dandori.log("control socket is 0660 root:kekkai, outsiders are refused")
out = a:succeed("stat -c '%a %U:%G' /run/kekkai/control.sock")
check(out:match("^%s*(.-)%s*$") == "660 root:kekkai", "socket mode", out)
local status
status, out = common.status(a, { user = "alice" })
check(status.node.public_key == keys.a.public, "alice's status", out)
out = a:fail("runuser -u mallory -- kekkai status --json 2>&1")
check(out:find("permission denied", 1, true), "mallory refused", out)

dandori.log("ping both ways over IPv4 and IPv6 overlay addresses")
a:wait_until_succeeds("ping -c 1 -W 1 " .. overlay4("b"), { timeout = 60 })
for _, case in ipairs({ { a, overlay4("b") }, { b, overlay4("a") }, { a, overlay6("b") }, { b, overlay6("a") } }) do
  out = case[1]:succeed("ping -c 3 -W 2 " .. case[2])
  check(out:find(" 0% packet loss", 1, true), "ping " .. case[2], out)
end

dandori.log("status --json shows the name, a direct path, a recent handshake and counters")
for _, case in ipairs({ { a, "b" }, { b, "a" } }) do
  local m, name = case[1], case[2]
  status, out = common.status(m)
  local peers = common.peers_with_key(status, keys[name].public)
  check(#peers == 1, "one peer " .. name, out)
  local p = peers[1]
  check(p.name == name, "peer name", out)
  check(p.path == "PATH_DIRECT", "direct path", out)
  check(p.endpoint == underlay(name) .. ":4802", "endpoint", out)
  for _, counter in ipairs({ "rx_bytes", "tx_bytes", "rx_packets", "tx_packets" }) do
    check(tonumber(p[counter] or "0") > 0, counter, out)
  end
  local handshake = tonumber(m:succeed("date -d '" .. p.last_handshake .. "' +%s"))
  local age = tonumber(m:succeed("date +%s")) - handshake
  check(age > -5 and age < 180, "handshake " .. age .. " s old", out)
end

dandori.log("an unlisted key gets no reply")
stranger:succeed("tcpdump -Z root -n -U -i eth1 -w /tmp/silence.pcap udp port 4802 >/tmp/tcpdump.log 2>&1 &")
stranger:wait_until_succeeds("grep -q listening /tmp/tcpdump.log")
out = stranger:fail("ping -c 3 -W 2 " .. overlay4("b"))
check(out:find(" 100% packet loss", 1, true), "stranger's ping lost", out)
-- Past REKEY_TIMEOUT, so message 1 has been retransmitted at least once.
dandori.sleep(6)
stranger:succeed("pkill -INT tcpdump")
stranger:wait_until_fails("pgrep tcpdump")
-- The test VLAN is a shared segment: eth1 also sees a <-> b traffic, so every filter names both
-- ends.
local sent = stranger:succeed(string.format(
  "tcpdump -n -r /tmp/silence.pcap 'src host %s and dst host %s and dst port 4802' 2>/dev/null",
  underlay("stranger"), underlay("b")))
local lines = select(2, sent:gsub("\n", "\n"))
check(lines >= 2, "message 1 sent at least twice", sent)
local replies = stranger:succeed(string.format(
  "tcpdump -n -r /tmp/silence.pcap 'src host %s and dst host %s' 2>/dev/null",
  underlay("b"), underlay("stranger")))
check(replies:match("^%s*$"), "no reply", replies)
status, out = common.status(stranger)
local peer = status.peers[1]
check(peer.path == "PATH_NONE" and peer.last_handshake == nil, "stranger has no path", out)

dandori.log("logs pass nisshi's schema v1, metrics pass masu's convention")
local metrics = "http://127.0.0.1:9480/metrics"
for _, case in ipairs({ { a, "b" }, { b, "a" } }) do
  -- Empty input passes the validator: the expected event must exist.
  case[1]:wait_until_succeeds(string.format(
    [[journalctl _SYSTEMD_UNIT=kekkai-node.service -o cat | grep -F '"event":"handshake-completed","peer":"%s"']],
    case[2]))
end
for _, m in ipairs({ a, b, stranger }) do
  common.validate(m, "kekkai-node", metrics)
end
for _, case in ipairs({ { a, "b" }, { b, "a" } }) do
  local text = case[1]:succeed("curl -sf " .. metrics)
  local ok = text:match('kekkai_handshakes_total{peer="' .. case[2] .. '",result="ok"} (%d+)')
  check(ok and tonumber(ok) >= 1, "handshakes ok with " .. case[2], text)
  check(text:find(string.format('kekkai_peer_path{peer="%s",via="direct"} 1', case[2]), 1, true),
    "direct path metric", text)
end
-- b dropped the stranger's message 1.
out = b:succeed("curl -sf " .. metrics)
check(out:find("kekkai_dropped_packets_total{", 1, true), "b's dropped packets", out)
