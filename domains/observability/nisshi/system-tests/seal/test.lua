-- Faked clock (NISSHI_FAKE_NOW): seal at start, manifest and chain checked with standard tools,
-- retention (2 days) keeping manifests, nisshi read across sealed and open days; ported from
-- nix/vm-tests.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local ROOT = common.ROOT
local m = common.start()

local function day(d)
  m:succeed("systemctl set-environment NISSHI_FAKE_NOW=2026-10-" .. d
    .. "T12:00:00Z && systemctl reset-failed nisshi && systemctl restart nisshi")
  common.wait_listening(m)
end

local function push(scenario)
  m:succeed("pusher " .. common.FIXTURES .. "/delivery/" .. scenario .. ".json")
end

local function sha256(path)
  return trim(m:succeed("sha256sum " .. path .. " | cut -d' ' -f1"))
end

local function manifest(d, expr)
  m:succeed("jq -e '" .. expr .. "' " .. ROOT .. "/node-a/2026-10-" .. d .. ".manifest.json")
end

day(19)
push("in-order")
local ls = m:succeed("ls " .. ROOT .. "/node-a")
check(not ls:find("manifest", 1, true), "open day not sealed", ls)

day(20)
dandori.log("first seal: manifest from the content, no previous link")
local data = ROOT .. "/node-a/2026-10-19.ndjson.zst"
local content = trim(m:succeed("zstdcat " .. data .. " | sha256sum | cut -d' ' -f1"))
local size = trim(m:succeed("zstdcat " .. data .. " | wc -c"))
manifest(19, '.v == 1 and .node == "node-a" and .day == "2026-10-19" and .records == 25 '
  .. 'and .content_sha256 == "' .. content .. '" and .uncompressed_bytes == ' .. size .. ' '
  .. 'and .prev_day == null and .prev_manifest_sha256 == null '
  .. 'and .min_ts == "2026-10-19T08:00:01.000000000Z" and .max_ts == "2026-10-19T08:00:25.000000000Z" '
  .. 'and .services == {"annai": 25} and (.streams | length) == 1 and .streams[0].first_seq == 1 '
  .. 'and .streams[0].last_seq == 25 and (.sealed_at | startswith("2026-10-20T12:00:00"))')
m:succeed("zstdcat " .. data .. " | jq -c . | wc -l | grep -qx 25")
local before = sha256(ROOT .. "/node-a/2026-10-19.manifest.json")
m:succeed("systemctl reset-failed nisshi && systemctl restart nisshi") -- idempotent
common.wait_listening(m)
check(sha256(ROOT .. "/node-a/2026-10-19.manifest.json") == before, "seal did not rewrite the manifest")
m:succeed("ls " .. ROOT .. "/node-a | grep -c manifest | grep -qx 1")
push("two-streams")
push("gap")

day(21)
dandori.log("second seal links to the first manifest")
local prev = sha256(ROOT .. "/node-a/2026-10-19.manifest.json")
manifest(20, '.prev_day == "2026-10-19" and .prev_manifest_sha256 == "' .. prev .. '" and .records == 46 '
  .. 'and .services == {"annai": 45, "nisshi": 1} and (.streams | length) == 4')
local head = sha256(ROOT .. "/node-a/2026-10-20.manifest.json")
m:succeed("store-curl -H 'Authorization: Bearer " .. common.READER .. "' " .. common.URL
  .. "/v1/status | jq -e '.chainHeads == {\"node-a\": \"" .. head .. "\"}'")
m:succeed("zstdcat " .. ROOT .. "/node-a/2026-10-20.ndjson.zst | jq -c 'select(.event == \"seq-gap\")'"
  .. " | grep -q '\"service\":\"nisshi\"'")
push("exact-duplicate")

dandori.log("nisshi read across sealed and open days, sorted by ts")
local read = "nisshi read " .. ROOT .. " --node node-a --service annai --event query "
  .. "--from 2026-10-19T07:00:00Z --to 2026-10-19T08:00:05Z"
local ts = {}
for t in m:succeed(read .. " | jq -r .ts"):gmatch("[^\n]+") do
  ts[#ts + 1] = t
end
check(#ts == 30, "30 records read", tostring(#ts))
check(ts[1] == "2026-10-19T07:00:01.000000000Z" and ts[11] == "2026-10-19T08:00:01.000000000Z"
  and ts[30] == "2026-10-19T08:00:05.000000000Z", "first, eleventh and last ts", table.concat(ts, "\n"))
m:succeed(read .. " | jq -r .ts | sort -c")
local only_b = trim(m:succeed("nisshi read " .. ROOT
  .. " --node node-a --from 2026-10-19T07:00:00Z --to 2026-10-19T07:59:59Z | wc -l"))
check(only_b == "10", "10 records before 08:00", only_b)

day(22)
dandori.log("retention deletes data, keeps manifests, verify passes")
m:succeed("test ! -e " .. ROOT .. "/node-a/2026-10-19.ndjson.zst")
m:succeed("test -e " .. ROOT .. "/node-a/2026-10-19.manifest.json")
m:succeed("test -e " .. ROOT .. "/node-a/2026-10-20.ndjson.zst")
m:succeed("ls " .. ROOT .. "/node-a | grep -c manifest | grep -qx 3")
m:succeed("nisshi read " .. ROOT
  .. " --node node-a --from 2026-10-19T07:00:00Z --to 2026-10-19T08:00:05Z | wc -l | grep -qx 25")
local metrics = m:succeed("curl -sS http://127.0.0.1:9474/metrics")
-- Counters restart with the process.
check(metrics:find('nisshi_seals_total{result="ok"} 1\n', 1, true), "one seal since the restart", metrics)

common.common_checks(m)

dandori.log("a tampered sealed day fails verify")
m:succeed("systemctl stop nisshi")
m:succeed("printf x | zstd -q >> " .. ROOT .. "/node-a/2026-10-20.ndjson.zst")
m:fail("nisshi verify " .. ROOT)
