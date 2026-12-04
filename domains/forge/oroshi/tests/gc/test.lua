-- O2 task 12, ported from nix/test-gc.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local STATE = "/var/lib/oroshi"
local METRICS = "http://127.0.0.1:9000/metrics"
local CACHE = "http://cache:8080/nix"
local LOCAL = "http://127.0.0.1:8081/nix"
local TOKEN = "oroshi-gc-test-builder-token"
-- Past retention (1 day) and the default one-hour orphan grace.
local CLOCK_MOVE = 3 * 86400
local NO_SUBSTITUTE = "--option substituters '' --option builders ''"

local cache, builder, host = dandori.machine("cache"), dandori.machine("builder"), dandori.machine("host")

dandori.start_all()
cache:wait_for_unit("oroshi.service")
common.wait_for_port(cache, 8080)
builder:succeed("umask 077; printf %s "
  .. common.quote("machine cache login builder password " .. TOKEN .. "\n") .. " > /root/cache.netrc")

local function status(target)
  return common.code(cache, LOCAL .. "/" .. target)
end

local function nar_url(path)
  local info = cache:succeed("curl -fsS " .. LOCAL .. "/" .. common.store_hash(path) .. ".narinfo")
  return info:match("\nURL: ([^\n]+)") or info:match("^URL: ([^\n]+)")
end

local function metric(series)
  return common.metric(cache, METRICS, series)
end

local function blob_files()
  local set = {}
  for _, f in ipairs(common.lines(cache:succeed("find " .. STATE .. "/blobs -type f | sort"))) do
    set[f] = true
  end
  return set
end

local function count(set)
  local n = 0
  for _ in pairs(set) do
    n = n + 1
  end
  return n
end

local function build(nonce, attr)
  local drv = trim(builder:succeed(string.format(
    "nix-instantiate /etc/oroshi-closure.nix --argstr nonce %s -A %s 2>/dev/null", nonce, attr)))
  return trim(builder:succeed("nix-store -q --outputs " .. drv)), drv
end

---Builds a closure a -> b; the post-build-hook uploads both.
local function build_closure(nonce)
  local a, drv = build(nonce, "a")
  local b = build(nonce, "b")
  builder:succeed("nix-store --realise " .. drv .. " " .. NO_SUBSTITUTE)
  local closure = common.lines(builder:succeed("nix-store -qR " .. a))
  table.sort(closure)
  local want = { a, b }
  table.sort(want)
  check(#closure == 2 and closure[1] == want[1] and closure[2] == want[2], "a's closure is a and b")
  check(builder:succeed("nix-store -q --references " .. a):find(common.store_hash(a), 1, true), "a references itself")
  for _, path in ipairs({ a, b }) do
    check(status(common.store_hash(path) .. ".narinfo") == "200", "uploaded " .. path)
  end
  return a, b
end

dandori.log("the gc units are installed, hardened and scheduled")
check(trim(cache:succeed("systemctl show -P ActiveState oroshi-gc.timer")) == "active", "timer active")
check(trim(cache:succeed("systemctl show -P Persistent oroshi-gc.timer")) == "yes", "timer persistent")
check(trim(cache:succeed("systemctl show -P Type oroshi-gc.service")) == "oneshot", "oneshot")
check(trim(cache:succeed("systemctl show -P User oroshi-gc.service")) == "oroshi", "runs as oroshi")
cache:succeed("systemd-analyze security --threshold=30 --no-pager oroshi-gc.service")
-- The test starts gc itself; the clock move must not trigger the timer.
cache:succeed("systemctl stop oroshi-gc.timer")

dandori.log("upload a rooted and an unrooted closure through the hook")
local rooted_a, rooted_b = build_closure("rooted")
builder:succeed("printf '%s\\n' " .. rooted_a .. " > /root/root-body")
check(common.code(builder, "-X PUT -H 'Authorization: Bearer " .. TOKEN .. "' --data-binary @/root/root-body "
  .. CACHE .. "/_oroshi/roots/release") == "204", "root set")
local kept = blob_files()
local unrooted_a, unrooted_b = build_closure("unrooted")
local unrooted_nars = { nar_url(unrooted_a), nar_url(unrooted_b) }
local expired = {}
for f in pairs(blob_files()) do
  if not kept[f] then
    expired[f] = true
  end
end
check(count(expired) == 2, "two new blobs")
local rooted = false
for _, e in ipairs(common.events(cache, "oroshi.service")) do
  rooted = rooted or (e.event == "root-set" and e.name == "release")
end
check(rooted, "a root-set event for release")
check(metric("oroshi_gc_last_success_timestamp_seconds") == 0, "gc never ran")

dandori.log("move the cache clock past retention")
cache:succeed(string.format("date -s @$(( $(date +%%s) + %d ))", CLOCK_MOVE))
local moved = tonumber(trim(cache:succeed("date +%s")))

dandori.log("an upload started after the clock move commits while gc runs")
local drv_large = trim(builder:succeed("nix-instantiate /etc/oroshi-large.nix --argstr nonce concurrent 2>/dev/null"))
local large = trim(builder:succeed("nix-store -q --outputs " .. drv_large))
builder:succeed("systemd-run --unit=oroshi-concurrent-build /etc/oroshi-concurrent-build " .. drv_large)
-- Best effort (ADR 0028): start gc once the NAR is in flight, or committed if it was faster.
cache:succeed(string.format(
  "timeout 600 sh -c 'until ls -A %s/tmp | grep -q . || curl -fsS -o /dev/null %s/%s.narinfo; do sleep 0.05; done'",
  STATE, LOCAL, common.store_hash(large)), { timeout = 620 })
cache:succeed("systemctl start oroshi-gc.service")
builder:wait_until_succeeds("test -e /root/concurrent-result", { timeout = 600 })
check(trim(builder:succeed("cat /root/concurrent-result")) == "ok", "the concurrent build uploaded",
  builder:succeed("journalctl -u oroshi-concurrent-build --no-pager"))
check(status(common.store_hash(large) .. ".narinfo") == "200", "the large narinfo")
check(status(nar_url(large)) == "200", "the large NAR")

dandori.log("the unrooted closure and its blobs are gone, the rooted one stays")
for _, path in ipairs({ unrooted_a, unrooted_b }) do
  check(status(common.store_hash(path) .. ".narinfo") == "404", "gone: " .. path)
end
for _, nar in ipairs(unrooted_nars) do
  check(status(nar) == "404", "gone: " .. nar)
end
local remaining = blob_files()
for f in pairs(expired) do
  check(not remaining[f], "expired blob swept: " .. f)
end
for f in pairs(kept) do
  check(remaining[f], "kept blob stays: " .. f)
end
local runs = {}
for _, e in ipairs(common.events(cache, "oroshi-gc.service")) do
  if e.event == "gc-run" then
    runs[#runs + 1] = e
  end
end
check(#runs == 1 and runs[1].err == nil, "one successful gc run")
check(runs[1].deleted_entries == 2 and runs[1].deleted_blobs == 2, "two entries and two blobs deleted")

dandori.log("host substitutes the rooted closure")
local out = host:succeed(string.format(
  "nix-store --realise %s --option substituters %s --option builders '' --option max-jobs 0 --option fallback false 2>&1",
  rooted_a, CACHE))
for _, path in ipairs({ rooted_a, rooted_b }) do
  check(out:find("copying path '" .. path .. "' from '" .. CACHE .. "'", 1, true), "substituted " .. path, out)
end
check(host:succeed("cat " .. rooted_a) == rooted_b .. "\n" .. rooted_a .. "\n", "rooted content")

dandori.log("gc metrics moved and every log line validates")
check(metric("oroshi_gc_last_success_timestamp_seconds") >= moved, "gc success after the clock move")
check(metric('oroshi_gc_runs_total{result="ok"}') == 1, "one ok run")
common.validate(cache, { "oroshi.service", "oroshi-gc.service" }, METRICS)
