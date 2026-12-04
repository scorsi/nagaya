-- O0 task 8, ported from nix/test-service.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local STATE = "/var/lib/oroshi"
local HEALTH = "http://127.0.0.1:8080/healthz"
local METRICS = "http://127.0.0.1:9000/metrics"

local machine = dandori.machine("machine")
dandori.start_all()
machine:wait_for_unit("oroshi.service")

dandori.log("notify readiness and service properties")
for prop, expected in pairs({
  Type = "notify",
  ActiveState = "active",
  LogRateLimitBurst = "30000",
  ProtectSystem = "strict",
  User = "oroshi",
}) do
  local actual = trim(machine:succeed("systemctl show -P " .. prop .. " oroshi.service"))
  check(actual == expected, prop .. ": " .. actual .. " ~= " .. expected)
end

dandori.log("health returns 200 with an empty body")
check(machine:succeed("curl -fsS -w '%{http_code}' " .. HEALTH) == "200", "empty 200")

local SERIES = 'oroshi_requests_total{module="other",method="GET",code="2xx"}'

dandori.log("live metrics validate and count a health request")
machine:succeed("masu validate --metrics " .. METRICS)
local before = common.metric(machine, METRICS, SERIES)
check(machine:succeed("curl -fsS -w '%{http_code}' " .. HEALTH) == "200", "empty 200")
check(common.metric(machine, METRICS, SERIES) == before + 1, "one more request")

dandori.log("state remains writable by oroshi and survives a restart")
machine:succeed("runuser -u oroshi -- sh -c 'echo persistent > " .. STATE .. "/service-test-marker'")
local pid = trim(machine:succeed("systemctl show -P MainPID oroshi.service"))
machine:succeed("systemctl restart oroshi.service")
machine:wait_for_unit("oroshi.service")
check(trim(machine:succeed("systemctl show -P MainPID oroshi.service")) ~= pid, "a new process")
check(machine:succeed("curl -fsS -w '%{http_code}' " .. HEALTH) == "200", "empty 200 after restart")
local marker = trim(machine:succeed("runuser -u oroshi -- cat " .. STATE .. "/service-test-marker"))
check(marker == "persistent", "the marker survived", marker)

dandori.log("startup events exist and every service log line validates")
local names = common.event_names(machine, "oroshi.service")
for _, e in ipairs({ "start", "listening", "metrics-listening", "ready" }) do
  check(names[e], "event " .. e)
end
common.validate(machine, { "oroshi.service" }, METRICS)
