-- v1.0 acceptance, ported from nix/tests/certificates.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check = dandori.check
local keys = common.keys()
local A, C, X = keys.a.public, keys.stranger.public, keys.lighthouse
local NODE = "kekkai-node.service"
local JOURNAL = "journalctl _SYSTEMD_UNIT=" .. NODE .. " -o cat"
local METRICS = "http://127.0.0.1:9480/metrics"
local BASE = dandori.data().base
local underlay = { a = "192.168.1.1", c = "192.168.1.3" }
local overlay4 = { a = "10.77.0.1", c = "10.77.0.3" }
local overlay6 = { a = "fd77::1", c = "fd77::3" }

local a, c = dandori.machine("a"), dandori.machine("c")

---@param s string
---@return string
local function trim(s)
  return (s:match("^%s*(.-)%s*$"))
end

---A file of the test PKI, made on a.
---@param name string
---@return string
local function pki(name)
  return trim(a:succeed("cat /root/pki/" .. name))
end

---@class Variant
---@field cert string the certificate file's name, without .cert
---@field ca? string the CA's, without .pub (default "ca")
---@field revoked? string[] files of deny-list entries

---Writes the node's file: the module's, plus `[pki]`, checked by the daemon.
---@param m Machine
---@param v Variant
local function configure(m, v)
  local entries = {}
  for _, f in ipairs(v.revoked or {}) do
    entries[#entries + 1] = '"' .. pki(f) .. '"'
  end
  m:succeed(string.format(
    "{ cat %s; echo; cat; } > /etc/kekkai/node.toml <<'EOF'\n"
      .. "[pki]\n"
      .. 'ca_keys = ["%s"]\n'
      .. 'certificate = "%s"\n'
      .. 'prefixes = ["10.77.0.0/24", "fd77::/64"]\n'
      .. "revoked = [%s]\n"
      .. "EOF\n"
      .. "kekkai-node config check --config /etc/kekkai/node.toml",
    BASE[m:name()], pki((v.ca or "ca") .. ".pub"), pki(v.cert .. ".cert"), table.concat(entries, ", ")))
end

---@param m Machine
---@param event string
---@param count integer
local function wait_event(m, event, count)
  m:wait_until_succeeds(
    string.format("[ $(%s | grep -c '\"event\":\"%s\"') -ge %d ]", JOURNAL, event, count),
    { timeout = 30 })
end

---The value of one series of the node's exposition, 0 when absent.
---@param m Machine
---@param series string
---@return number
local function sample(m, series)
  local text = m:succeed("curl -sf " .. METRICS)
  for line in text:gmatch("[^\n]+") do
    if line:sub(1, #series + 1) == series .. " " then
      return tonumber(line:match("^%S+ (%S+)")) or 0
    end
  end
  return 0
end

---@param m Machine
---@param reason string
---@return number
local function drops(m, reason)
  return sample(m, 'kekkai_dropped_packets_total{reason="certificate_' .. reason .. '"}')
end

---@param reason string
---@param before number
local function wait_drop(reason, before)
  a:wait_until_succeeds(string.format(
    "curl -sf %s | grep -F 'reason=\"certificate_%s\"}' | awk '$2 > %d { moved = 1 } END { exit !moved }'",
    METRICS, reason, before), { timeout = 60 })
end

---Fails unless a lists no peer with C's key.
local function a_lists_no_c()
  local status, text = common.status(a)
  check(#common.peers_with_key(status, C) == 0, "a lists no peer with C's key", text)
end

---@param m Machine
---@return string
local function pid(m)
  return trim(m:succeed("systemctl show -P MainPID " .. NODE))
end

---Rewrites the node's file and reloads it, waiting for the daemon's reloaded event.
---@param m Machine
---@param v Variant
local function reload(m, v)
  local reloads = tonumber(trim(m:succeed(JOURNAL .. " | grep -c '\"event\":\"reloaded\"' || true")))
  configure(m, v)
  m:succeed("systemctl reload " .. NODE)
  wait_event(m, "reloaded", reloads + 1)
end

common.boot(a, c)
a:succeed("kekkai-test-pki /root/pki")
-- A's deny list starts with the revoked certificate; C starts with an expired one.
configure(a, { cert = "a", revoked = { "c-revoked.deny" } })
configure(c, { cert = "c-expired" })
for _, m in ipairs({ a, c }) do
  m:succeed("systemctl start " .. NODE)
  m:wait_for_unit(NODE)
end
-- Every datagram A sends to C's kekkai port, from the first message 1 on.
c:succeed(string.format(
  "tcpdump -Z root -n -U -i eth1 -w /tmp/a-to-c.pcap 'src host %s and dst host %s and dst port 4802' >/tmp/tcpdump.log 2>&1 &",
  underlay.a, underlay.c))
c:wait_until_succeeds("grep -q listening /tmp/tcpdump.log")

dandori.log("status, log and metric of the own certificate")
local status, text = common.status(a)
local own = status.node.certificate
check(own.name == "a" and #own.fingerprint == 44, "a's own certificate", text)
local not_after = tonumber(trim(a:succeed("date -d '" .. own.not_after .. "' +%s")))
local left = not_after - tonumber(trim(a:succeed("date +%s")))
-- Signed for 20 days by this run.
check(left > 19 * 86400 and left <= 20 * 86400, "a's certificate has " .. left .. " s left", text)
wait_event(a, "certificate-expiring", 1)
local gauge = sample(a, "kekkai_certificate_remaining_seconds")
check(math.abs(gauge - left) < 120, string.format("remaining seconds gauge %d, %d left", gauge, left))
-- C's own certificate has expired: it starts all the same and warns.
wait_event(c, "certificate-expiring", 1)
check(sample(c, "kekkai_certificate_remaining_seconds") < 0, "c's certificate has expired")

dandori.log("expired, other CA, foreign key and revoked certificates get no reply")
for _, case in ipairs({
  { reason = "expired" },
  { reason = "bad_signature", variant = { cert = "c-other-ca", ca = "other" } },
  { reason = "revoked", variant = { cert = "c-revoked" } },
}) do
  local before = drops(a, case.reason)
  if case.variant then
    reload(c, case.variant)
  end
  c:fail("ping -c 3 -W 1 " .. overlay4.a)
  wait_drop(case.reason, before)
  a_lists_no_c()
end
-- x's certificate is answered; the same message carrying C's certificate is not.
local forge = "forge-init " .. X.private .. " " .. A
c:succeed(forge .. " " .. pki("x.cert") .. " " .. underlay.a .. " 4802")
local before = drops(a, "wrong_key")
c:fail(forge .. " " .. pki("c.cert") .. " " .. underlay.a .. " 4802")
wait_drop("wrong_key", before)
a_lists_no_c()
c:succeed("pkill -INT tcpdump")
c:wait_until_fails("pgrep tcpdump")
local replies = c:succeed("tcpdump -n -r /tmp/a-to-c.pcap 2>/dev/null")
check(trim(replies) == "", "a never replied to c", replies)

dandori.log("C, listed nowhere, initiates to A and pings it")
reload(c, { cert = "c" })
c:wait_until_succeeds("ping -c 1 -W 1 " .. overlay4.a, { timeout = 60 })
c:succeed("ping -c 2 -W 2 " .. overlay6.a)
-- A routes C's certificate addresses (spec §4.4).
a:succeed("ping -c 2 -W 2 " .. overlay4.c)
status, text = common.status(a)
local p = common.peers_with_key(status, C)[1]
check(p and p.name == "c" and p.path == "PATH_DIRECT", "a lists c, on a direct path", text)
check(#p.addresses == 2 and p.addresses[1] == overlay4.c .. "/32" and p.addresses[2] == overlay6.c .. "/128",
  "c's certificate addresses", text)
check(p.certificate.name == "c" and p.certificate.groups == nil, "c's certificate in a's status", text)
-- A static peer has no certificate in status, even though it sent one.
status, text = common.status(c)
check(common.peers_with_key(status, A)[1].certificate == nil, "a, static for c, shows no certificate", text)
check(status.node.certificate.name == "c", "c's own certificate", text)

dandori.log("adding C to A's deny list and reloading cuts C at once")
local pid_before, revoked_before = pid(a), drops(a, "revoked")
reload(a, { cert = "a", revoked = { "c-revoked.deny", "c-key.deny" } })
a_lists_no_c()
c:fail("ping -c 3 -W 1 " .. overlay4.a)
-- C's next message 1 is refused as revoked.
c:succeed("timeout 60 ping -i 1 " .. overlay4.a .. " >/dev/null 2>&1 &")
wait_drop("revoked", revoked_before)
check(pid(a) == pid_before, "a reloaded, not restarted")

dandori.log("logs pass nisshi's schema v1, metrics pass masu's convention")
for _, m in ipairs({ a, c }) do
  common.validate(m, "kekkai-node", METRICS)
end
