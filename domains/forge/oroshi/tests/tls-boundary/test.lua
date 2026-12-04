-- O1 task 17, ported from nix/test-tls-boundary.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local INTERNAL, PUBLIC = "192.168.1.1", "192.168.2.1"
local CACHE = "https://oroshi.example.org/nix"
local METRICS = "http://127.0.0.1:9000/metrics"
local CURL = "curl -sS --connect-timeout 5 --cacert /etc/ssl/certs/ca-certificates.crt"

local cache, client, outside = dandori.machine("cache"), dandori.machine("client"), dandori.machine("outside")

dandori.start_all()
cache:wait_for_unit("oroshi.service")
cache:wait_for_unit("nginx.service")
common.wait_for_port(cache, 443, INTERNAL)
common.wait_for_port(cache, 80, PUBLIC)
client:wait_for_unit("multi-user.target")
outside:wait_for_unit("multi-user.target")

---curl fails to connect: 7, refused or no route; 28, connect timeout (a firewall drop).
local function unreachable(m, url)
  local status, out = m:execute(CURL .. " -o /dev/null " .. url .. " 2>&1")
  check(status == 7 or status == 28, url .. ": curl exited " .. status, out)
end

local function code(m, args)
  return common.code(m, "--connect-timeout 5 --cacert /etc/ssl/certs/ca-certificates.crt " .. args)
end

---A store path added and signed on the client.
local function signed_path(name)
  local nonce = trim(client:succeed("cat /proc/sys/kernel/random/uuid"))
  client:succeed(string.format("echo %s-%s > /root/%s", name, nonce, name))
  local path = trim(client:succeed(string.format("nix store add-file --name oroshi-%s-%s /root/%s 2>/dev/null", name, nonce, name)))
  client:succeed("nix store sign --key-file /etc/oroshi-signing.sec " .. path)
  return path
end

dandori.log("the plain HTTP backend listens on loopback only")
local sockets = common.lines(cache:succeed("ss -Hltn 'sport = :8080'"))
check(#sockets > 0, "something listens on 8080")
for _, s in ipairs(sockets) do
  local fields = {}
  for f in s:gmatch("%S+") do
    fields[#fields + 1] = f
  end
  check(fields[4] == "127.0.0.1:8080", "8080 on loopback only", s)
end

dandori.log("anonymous reads work through the internal TLS listener")
local info = client:succeed(CURL .. " -f " .. CACHE .. "/nix-cache-info")
check(info:find("StoreDir: /nix/store\n", 1, true), "nix-cache-info", info)

dandori.log("authenticated writes work through TLS and anonymous writes are refused")
local p = signed_path("uploaded")
local nar = "nar/" .. string.rep("0", 52) .. ".nar"
check(code(client, "-X PUT -H 'Expect: 100-continue' -T /root/uploaded " .. CACHE .. "/" .. nar) == "401", "anonymous PUT")
client:succeed(string.format("nix copy --option netrc-file /etc/oroshi-upload.netrc --to '%s?compression=zstd' %s", CACHE, p))
local narinfo = client:succeed(CURL .. " -f " .. CACHE .. "/" .. common.store_hash(p) .. ".narinfo")
check(narinfo:find("StorePath: " .. p .. "\n", 1, true) and narinfo:find("Sig: tls-boundary.example.org-1:", 1, true),
  "the uploaded narinfo", narinfo)

dandori.log("nix copy substitutes anonymously over TLS with the test CA trusted")
client:succeed("nix store delete " .. p)
client:fail("nix-store --check-validity " .. p)
local out = client:succeed("nix copy --option narinfo-cache-negative-ttl 0 --from " .. CACHE .. " " .. p .. " 2>&1")
client:succeed("nix-store --check-validity " .. p)
check(client:succeed("cat " .. p):sub(1, 9) == "uploaded-", "substituted content", out)

dandori.log("a miss is 404 without upstream traffic and clients use their next substituter")
local q = signed_path("next")
client:succeed("nix copy --to file:///root/next-cache " .. q)
client:succeed("nix store delete " .. q)
-- Count every new connection oroshi opens, DNS included.
cache:succeed("iptables -w -I OUTPUT 1 -m owner --uid-owner oroshi -m conntrack --ctstate NEW")
check(code(client, CACHE .. "/" .. common.store_hash(q) .. ".narinfo") == "404", "a miss")
out = client:succeed(string.format(
  "nix-store --realise %s --option substituters '%s file:///root/next-cache' 2>&1", q, CACHE))
check(out:find("copying path '" .. q .. "' from 'file:///root/next-cache'", 1, true), "the next substituter", out)
local rule = cache:succeed("iptables -w -nvxL OUTPUT 1")
check(rule:match("^%s*(%S+)") == "0", "no connection from oroshi", rule)

dandori.log("internal peers cannot reach the backend or a plain listener directly")
unreachable(client, "http://" .. INTERNAL .. ":8080/healthz")
unreachable(client, "http://oroshi.example.org/nix/nix-cache-info")

dandori.log("the outside peer has no route to oroshi")
unreachable(outside, CACHE .. "/nix-cache-info")
unreachable(outside, "https://" .. PUBLIC .. "/nix/nix-cache-info")
for _, address in ipairs({ INTERNAL, PUBLIC }) do
  unreachable(outside, "http://" .. address .. ":8080/healthz")
end
-- The public listener is reachable but routes nothing to oroshi.
local body = outside:succeed(
  "curl -sS -H 'Host: oroshi.example.org' -w '%{http_code}' http://" .. PUBLIC .. "/nix/nix-cache-info")
check(body:sub(-3) == "404" and not body:find("StoreDir", 1, true), "the public listener", body)

dandori.log("cache logs and metrics validate")
local names = common.event_names(cache, "oroshi.service")
check(names["upload-committed"] and names["auth-refused"], "upload and refusal events")
common.validate(cache, { "oroshi.service" }, METRICS)
