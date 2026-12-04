-- v0.3 acceptance, ported from nix/tests/firewall.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local keys = common.keys()
local A, C = keys.a.public, keys.stranger.public
local A4, B4, B6 = "10.77.0.1", "10.77.0.2", "fd77::2"

local a, b, c = dandori.machine("a"), dandori.machine("b"), dandori.machine("c")

---The firewall drops m's status counts for a peer.
---@param m Machine
---@param key string
---@return number
local function drops(m, key)
  return tonumber(common.peer(m, key).firewall_drops or "0") or 0
end

---@param target string
---@param port integer
---@return string
local function tcp(target, port)
  return string.format("socat -u TCP:%s:%d,connect-timeout=4 - 2>&1", target, port)
end

-- One request datagram: socat's default UDP shut-null would follow it with an empty one, which
-- a UDP-LISTEN fork parent may take before its child connects, forking a second child that
-- answers too.
---@param target string
---@param port integer
---@return string
local function udp(target, port)
  return string.format("echo query | socat -T 4 - UDP:%s:%d,shut-none 2>&1", target, port)
end

dandori.start_all()
for _, m in ipairs({ a, b, c }) do
  m:wait_for_unit("kekkai-node.service")
end
-- TCP services answer their port number; dual stack.
for _, port in ipairs({ 22, 8443 }) do
  b:succeed(string.format(
    "socat TCP6-LISTEN:%d,ipv6only=0,fork,reuseaddr SYSTEM:'echo b%d' >/dev/null 2>&1 &", port, port))
end
a:succeed("socat UDP6-LISTEN:53,ipv6only=0,fork,reuseaddr SYSTEM:'echo a53' >/dev/null 2>&1 &")
a:succeed("socat TCP6-LISTEN:53,ipv6only=0,fork,reuseaddr SYSTEM:'echo a53' >/dev/null 2>&1 &")

dandori.log("the module writes allow_inbound and config check accepts it")
local out = b:succeed("cat /etc/kekkai/node.toml; kekkai-node config check 2>&1")
check(out:find('allow_inbound = ["tcp/22"]', 1, true) and out:match(": ok%s*$"), "allow_inbound written", out)

dandori.log("ICMP always passes, also from a peer with no rule")
for _, case in ipairs({ { a, B4 }, { c, B4 }, { c, "fd77::1" } }) do
  case[1]:wait_until_succeeds("ping -c 1 -W 1 " .. case[2], { timeout = 60 })
  out = case[1]:succeed("ping -c 3 -W 2 " .. case[2])
  check(out:find(" 0% packet loss", 1, true), "ping " .. case[2], out)
end

dandori.log("a reaches tcp/22 on b over IPv4 and IPv6")
for _, target in ipairs({ B4, "[" .. B6 .. "]" }) do
  out = a:wait_until_succeeds(tcp(target, 22), { timeout = 30 })
  check(trim(out) == "b22", "tcp/22 on " .. target, out)
end

dandori.log("another port from a is dropped: timeout, no reset over the tunnel")
a:succeed("tcpdump -Z root -n -U -i kekkai0 -w /tmp/8443.pcap tcp port 8443 >/tmp/tcpdump.log 2>&1 &")
a:wait_until_succeeds("grep -q listening /tmp/tcpdump.log")
local before = drops(b, A)
out = a:fail(tcp(B4, 8443))
check(not out:find("b8443", 1, true) and not out:lower():find("refused", 1, true), "tcp/8443 timed out", out)
a:succeed("pkill -INT tcpdump")
a:wait_until_fails("pgrep tcpdump")
local syns = a:succeed("tcpdump -n -r /tmp/8443.pcap 'tcp[tcpflags] & tcp-syn != 0' 2>/dev/null")
check(trim(syns) ~= "", "a sent a SYN", syns)
local resets = a:succeed("tcpdump -n -r /tmp/8443.pcap 'tcp[tcpflags] & tcp-rst != 0' 2>/dev/null")
check(trim(resets) == "", "no reset came back", resets)
local after = drops(b, A)
check(after > before, string.format("firewall_drops for a on b: %d -> %d", before, after))

dandori.log("the same tcp/22 from another peer is dropped and counted")
out = c:fail(tcp(B4, 22))
check(not out:find("b22", 1, true), "c refused tcp/22", out)
local n = drops(b, C)
check(n > 0, "firewall_drops for c on b: " .. n)
-- The drop is the firewall's, not a missing session.
local p, text = common.peer(b, C)
check(p.path == "PATH_DIRECT", "c is on a direct path", text)

dandori.log("UDP and TCP requests to a's allowed service get their replies (flow table)")
for _, m in ipairs({ b, c }) do
  out = m:succeed(udp(A4, 53))
  check(trim(out) == "a53", m:name() .. " gets a's udp/53 reply", out)
  out = m:succeed(tcp(A4, 53))
  check(trim(out) == "a53", m:name() .. " gets a's tcp/53 reply", out)
end
-- b has no rule for a's udp/53 replies: they passed as replies to b's own flow.
check(drops(b, A) == after, "no new drop for a's replies")
local status
status, text = common.status(b)
local fw = status.firewall
check(tonumber(fw.udp_flows or "0") >= 1 and tonumber(fw.udp_flows_max) == 4096, "udp flows", text)
-- An unsolicited UDP datagram from a to b is not a reply and has no rule.
b:succeed("socat UDP6-LISTEN:5353,ipv6only=0,fork,reuseaddr SYSTEM:'echo b5353' >/dev/null 2>&1 &")
out = a:succeed(udp(B4, 5353) .. " || true")
check(not out:find("b5353", 1, true), "unsolicited udp/5353 dropped", out)

dandori.log("the rules survive a service restart")
b:succeed("systemctl restart kekkai-node.service")
b:wait_for_unit("kekkai-node.service")
p, text = common.peer(b, A)
check(#p.allow_inbound == 1 and p.allow_inbound[1] == "tcp/22", "a's rules on b", text)
check(tonumber(p.firewall_drops or "0") == 0, "counters reset by the restart", text)
out = a:wait_until_succeeds(tcp(B4, 22), { timeout = 60 })
check(trim(out) == "b22", "tcp/22 after the restart", out)
out = a:fail(tcp(B4, 8443))
check(not out:find("b8443", 1, true), "tcp/8443 still dropped", out)
n = drops(b, A)
check(n > 0, "firewall_drops for a on b after the restart: " .. n)
