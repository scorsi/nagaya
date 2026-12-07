-- Ported from nix/vm-test.nix: genkan in front of one HTTP backend and one static root, two
-- hostnames, self-signed certificates.
local dandori = require("dandori")

local check = dandori.check
local machine = dandori.machine("machine")
local data = dandori.data()
local certs = data.certs
local ca = data.ca
local testkit = data.testkit

---@param host string
---@param path? string
---@param extra? string
---@return string
local function curl(host, path, extra)
  path = path or "/"
  extra = extra or ""
  local cmd = string.format(
    "curl -sS --cacert %s --resolve %s:443:127.0.0.1 %s -w ' %%{http_code}' https://%s%s",
    ca, host, extra, host, path)
  return machine:succeed(cmd)
end

---@param sni? string
---@return string
local function subject(sni)
  sni = sni or "app.test"
  return machine:succeed(string.format(
    "openssl s_client -connect 127.0.0.1:443 -servername %s </dev/null 2>/dev/null"
    .. " | openssl x509 -noout -subject",
    sni))
end

machine:wait_for_unit("backend.service")
machine:wait_for_unit("genkan.service")
machine:wait_until_succeeds("ss -ltnH sport = :443 | grep -q .")

dandori.log("http route with trusted forwarding headers")
local out = curl("app.test", "/", "-H 'X-Forwarded-For: 6.6.6.6' -H 'X-Forwarded-Host: evil'")
check(out == "host=app.test for=127.0.0.1 proto=https fhost=app.test 200", "forwarding headers", out)

dandori.log("static route")
out = curl("site.test")
check(out == "home\n 200", "site index", out)
out = curl("site.test", "/docs/")
check(out == "docs\n 200", "site docs", out)
out = curl("site.test", "/bare/x.txt")
check(out == "x\n 200", "site bare file", out)
out = curl("site.test", "/bare/")
check(out:sub(-4) == " 404", "directory listing served", out)
out = curl("site.test", "/missing")
check(out:sub(-4) == " 404", "missing path", out)

dandori.log("unknown SNI fails the handshake")
machine:fail("curl -sS -k --resolve other.test:443:127.0.0.1 https://other.test/")

dandori.log("gRPC bidi stream over h2c: silent past 60 s, trailers relayed")
machine:wait_for_unit("h2c-backend.service")
out = machine:succeed(string.format("%s h2c client 127.0.0.1:443 grpc.test %s 65s", testkit, ca))
check(out:find("ok alpn=h2 grpc-status=3 grpc-message=probe grpc-status-details-bin=CAMSBGRldGFpbA", 1, true) ~= nil,
  "grpc bidi stream", out)
out = curl("grpc.test", "/proto", "--http2")
check(out == "HTTP/2.0 200", "grpc http2", out)
out = curl("grpc.test", "/proto", "--http1.1")
check(out == "HTTP/1.1 200", "grpc http1.1", out)

local pid = dandori.trim(machine:succeed("systemctl show -P MainPID genkan"))

dandori.log("a certificate missing at boot is not ready, then served after a reload")
machine:wait_until_succeeds("journalctl _SYSTEMD_UNIT=genkan.service -o cat"
  .. " | grep -F '\"event\":\"certificate-not-ready\",\"certificate\":\"late\"'")
machine:fail("curl -sS -k --resolve late.test:443:127.0.0.1 https://late.test/")
-- nspawn refuses to give the files to genkan's group (the build is root in a user namespace
-- over a range of uids only), where the NixOS test used install -g genkan with 0640: here the
-- key is world-readable instead. The check below is about the reload, not the permissions.
machine:succeed("mkdir -p /var/lib/hanko/late")
machine:succeed(string.format("cp %s/first.pem /var/lib/hanko/late/fullchain.pem", certs))
machine:succeed(string.format("cp %s/first.key /var/lib/hanko/late/key.pem", certs))
machine:succeed("chmod 755 /var/lib/hanko/late && chmod 644 /var/lib/hanko/late/fullchain.pem /var/lib/hanko/late/key.pem")
machine:succeed("systemctl reload genkan")
machine:wait_until_succeeds("curl -sS -k --resolve late.test:443:127.0.0.1 https://late.test/")
out = subject("late.test")
check(out:find("first", 1, true) ~= nil, "late cert subject", out)

dandori.log("reload picks up a rotated certificate")
out = subject()
check(out:find("first", 1, true) ~= nil, "subject before rotation", out)
machine:succeed(string.format("cp %s/rotated.pem /var/lib/hanko/test/fullchain.pem", certs))
machine:succeed(string.format("cp %s/rotated.key /var/lib/hanko/test/key.pem", certs))
machine:succeed("systemctl reload genkan")
machine:wait_until_succeeds("openssl s_client -connect 127.0.0.1:443 -servername app.test"
  .. " </dev/null 2>/dev/null | openssl x509 -noout -subject | grep rotated")
out = curl("site.test")
check(out == "home\n 200", "site after rotation", out)

dandori.log("failed reload keeps the running config")
machine:succeed("echo garbage > /var/lib/hanko/test/fullchain.pem")
machine:succeed("systemctl reload genkan")
machine:wait_until_succeeds("journalctl -u genkan -o cat | grep -F '\"event\":\"reload-failed\"'")
out = subject()
check(out:find("rotated", 1, true) ~= nil, "subject after failed reload", out)
out = curl("app.test")
check(out:sub(-4) == " 200", "app after failed reload", out)

check(dandori.trim(machine:succeed("systemctl show -P MainPID genkan")) == pid, "genkan restarted")

-- Only genkan's own lines: `-u` would add PID 1's "Started …", which is not JSON.
local journal = "journalctl _SYSTEMD_UNIT=genkan.service -o cat"

dandori.log("every log line passes the log schema")
local cases = {
  { '"event":"request"', '"route":"app.test"', '"path":"/"', '"tls":"1.3"', '"status":200' },
  { '"event":"request"', '"route":"site.test"', '"path":"/missing"', '"status":404' },
  { '"event":"request"', '"route":"grpc.test"', '"path":"/echo.Echo/Bidi"', '"proto":"HTTP/2.0"', '"status":200' },
  { '"event":"tls-handshake-error"' },
  { '"event":"listening"', '"listener":"default"' },
}
for _, fields in ipairs(cases) do
  local cmd = journal
  for _, field in ipairs(fields) do
    cmd = cmd .. " | grep -F '" .. field .. "'"
  end
  machine:wait_until_succeeds(cmd)
end
machine:succeed(journal .. " | nisshi validate --logs")

---@return string
local function scrape()
  return machine:succeed("curl -sS http://127.0.0.1:9101/metrics")
end

---@param route string
---@return integer
local function requests_total(route)
  local prefix = string.format('genkan_requests_total{listener="default",route="%s",method="GET",code="2xx"} ', route)
  local total = 0
  for line in scrape():gmatch("[^\n]+") do
    if line:sub(1, #prefix) == prefix then
      total = total + (tonumber(line:sub(#prefix + 1)) or 0)
    end
  end
  return total
end

dandori.log("metrics pass the metric convention and count requests")
machine:succeed("masu validate --metrics http://127.0.0.1:9101/metrics")
out = scrape()
check(out:find(string.format('genkan_build_info{version="%s"} 1', data.version), 1, true) ~= nil,
  "build_info metric", out)
check(out:find('genkan_tls_handshake_errors_total{listener="default"} ', 1, true) ~= nil,
  "tls handshake errors metric", out)
check(out:find('genkan_certificate_expiry_timestamp_seconds{certificate="test"} ', 1, true) ~= nil,
  "certificate expiry metric", out)
local before = requests_total("app.test")
check(before > 0, "requests_total before > 0", out)
curl("app.test")
check(requests_total("app.test") == before + 1, "requests_total incremented")
