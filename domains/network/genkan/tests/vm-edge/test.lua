-- Ported from nix/vm-test-edge.nix: two genkan instances and a client.
local dandori = require("dandori")

local check = dandori.check
local edge = dandori.machine("edge")
local homelab = dandori.machine("homelab")
local client = dandori.machine("client")
local data = dandori.data()
local ca = data.ca
local testkit = data.testkit
local EDGE, HOMELAB, CLIENT = data.edgeIP, data.homelabIP, data.clientIP
local journal = "journalctl _SYSTEMD_UNIT=genkan.service -o cat"

---@param host string
---@param ip string
---@param extra? string
---@return string
local function curl(host, ip, extra)
  extra = extra or ""
  return client:succeed(string.format(
    "curl -sS --cacert %s --resolve %s:443:%s %s -w ' %%{http_code}' https://%s/",
    ca, host, ip, extra, host))
end

dandori.start_all()
homelab:wait_for_unit("backend.service")
homelab:wait_for_unit("ssh-backend.service")
homelab:wait_until_succeeds("ss -ltnH sport = :2222 | grep -q .")
-- Type=notify: ready once every listener is bound.
homelab:wait_for_unit("genkan.service")
edge:wait_for_unit("genkan.service")
client:wait_for_unit("multi-user.target")

dandori.log("public HTTPS through the edge: the backend sees the client's address")
local out = curl("app.test", EDGE)
check(out == string.format("host=app.test for=%s proto=https fhost=app.test 200", CLIENT),
  "edge forwarding", out)

dandori.log("a public SNI does not reach a host the PROXY listener does not serve (G8)")
out = curl("app.test", EDGE, "-H 'Host: internal.test'")
check(out:sub(-4) == " 404", "internal via edge", out)
out = curl("internal.test", HOMELAB)
check(out == string.format("host=internal.test for=%s proto=https fhost=internal.test 200", CLIENT),
  "internal direct", out)

dandori.log("unknown SNI on the edge is closed")
client:fail(string.format("curl -sS -k --resolve internal.test:443:%s https://internal.test/", EDGE))

dandori.log("a source outside a route's allow-list is closed (ADR 0017)")
client:fail(string.format("curl -sS -k --resolve denied.test:443:%s https://denied.test/", EDGE))

dandori.log("the PROXY listener closes a peer outside trusted_sources")
client:fail(string.format("curl -sS -k --resolve app.test:8443:%s https://app.test:8443/", HOMELAB))

dandori.log("port 80 on the edge redirects to https, nothing forwarded (v1.1)")
out = client:succeed(string.format("curl -sSI -H 'Host: app.test' http://%s/p?q=1", EDGE))
check(out:sub(1, 12) == "HTTP/1.1 301", "redirect status", out)
check(out:find("Location: https://app.test/p?q=1\r\n", 1, true) ~= nil, "redirect location", out)

dandori.log("git SSH by port, without PROXY header, half-close carried both ways")
out = client:succeed(string.format("%s tcp-client %s", testkit, EDGE))
check(out == string.format("ping from %s", EDGE), "ssh passthrough", out)

dandori.log("a reload keeps passthrough")
edge:succeed("systemctl reload genkan")
edge:wait_until_succeeds(journal .. " | grep -F '\"event\":\"reloaded\"'")
out = curl("app.test", EDGE)
check(out:sub(-4) == " 200", "after reload", out)

dandori.log("every log line passes the log schema")
local cases = {
  {
    machine = edge,
    lines = {
      { '"event":"connection"', '"route":"homelab-https"', string.format('"client":"%s"', CLIENT), '"sni":"app.test"' },
      { '"event":"connection"', '"route":"git-ssh"', string.format('"client":"%s"', CLIENT), '"sni":"-"' },
      { '"event":"connection-rejected"', '"listener":"https"', '"reason":"unknown-sni"' },
      { '"event":"connection-rejected"', '"route":"denied"', string.format('"client":"%s:', CLIENT), '"reason":"source-not-allowed"' },
      { '"event":"request"', '"listener":"http-redirect"', '"route":"-"', '"status":301' },
    },
  },
  {
    machine = homelab,
    lines = {
      { '"event":"request"', '"listener":"edge"', '"route":"app.test"', string.format('"client":"%s"', CLIENT) },
      { '"event":"connection-rejected"', '"listener":"edge"', '"reason":"untrusted-peer"' },
    },
  },
}

for _, group in ipairs(cases) do
  for _, fields in ipairs(group.lines) do
    local cmd = journal
    for _, field in ipairs(fields) do
      cmd = cmd .. " | grep -F '" .. field .. "'"
    end
    group.machine:wait_until_succeeds(cmd)
  end
  group.machine:succeed(journal .. " | nisshi validate --logs")
end

dandori.log("metrics pass the metric convention and count passthrough")
for _, m in ipairs({ edge, homelab }) do
  m:succeed("masu validate --metrics http://127.0.0.1:9101/metrics")
end
out = edge:succeed("curl -sS http://127.0.0.1:9101/metrics")
check(out:find('genkan_connections_total{listener="https",route="homelab-https"} ', 1, true) ~= nil,
  "edge connections homelab-https", out)
check(out:find('genkan_connections_total{listener="ssh",route="git-ssh"} 1', 1, true) ~= nil,
  "edge connections git-ssh", out)
check(out:find('genkan_connections_rejected_total{listener="https",reason="unknown-sni"} 1', 1, true) ~= nil,
  "edge rejected unknown-sni", out)
check(out:find('genkan_connections_rejected_total{listener="https",reason="source-not-allowed"} 1', 1, true) ~= nil,
  "edge rejected source-not-allowed", out)
check(out:find('route="denied"', 1, true) == nil, "denied route never counted", out)
out = homelab:succeed("curl -sS http://127.0.0.1:9101/metrics")
check(out:find('genkan_connections_rejected_total{listener="edge",reason="untrusted-peer"} 1', 1, true) ~= nil,
  "homelab rejected untrusted-peer", out)
