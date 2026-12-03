-- Every scenario of fixtures/delivery/ (ADR 0012), then metrics and status; ported from
-- nix/vm-tests.nix. Counters live in process memory and reset on restart, so the metrics are
-- scraped after the scenarios without a restart step, before the ones that restart the store.
local dandori = require("dandori")
local common = require("common")

local check = dandori.check
local m = common.start()

dandori.log("delivery scenarios without a restart")
m:succeed("pusher $(grep -L '\"restart\"' " .. common.FIXTURES .. "/delivery/*.json)")

dandori.log("a reader token may not push (ADR 0013)")
local code = dandori.trim(m:succeed("store-curl -o /dev/null -w '%{http_code}' -H 'Authorization: Bearer "
  .. common.READER .. "' -H 'Content-Encoding: zstd' --data-binary x " .. common.URL .. "/v1/push"))
check(code == "403", "reader push refused", code)

dandori.log("metrics on loopback, in the convention")
local metrics = m:succeed("curl -sS http://127.0.0.1:9474/metrics")
-- auth: 2x401, disk-full: 1x507, gap: 1 seq gap, stream-owner: 1x403 (fixtures/delivery/);
-- the reader push: 1x403.
for _, want in ipairs({
  'nisshi_records_total{source_node="node-a"} ',
  "nisshi_seq_gaps_total 1\n",
  'nisshi_push_requests_total{code="507"} 1\n',
  'nisshi_push_requests_total{code="401"} 2\n',
  'nisshi_push_requests_total{code="403"} 2\n',
  "nisshi_disk_free_bytes ",
  'nisshi_build_info{version="' .. dandori.data().version .. '"} 1\n',
}) do
  check(metrics:find(want, 1, true), "metric " .. want, metrics)
end
for line in metrics:gmatch("[^\n]+") do
  check(line:sub(1, 1) == "#" or line:sub(1, 7) == "nisshi_", "only nisshi_ metrics", line)
end

dandori.log("delivery scenarios with a restart")
m:succeed("pusher $(grep -l '\"restart\"' " .. common.FIXTURES .. "/delivery/*.json)")

common.common_checks(m)

dandori.log("status for the reader token only")
m:succeed("store-curl -H 'Authorization: Bearer " .. common.READER .. "' " .. common.URL .. "/v1/status"
  .. " | jq -e '(.streams | length) >= 10 and .diskReserveBytes == \"" .. 8 * 1024 * 1024
  .. "\" and .chainHeads == {}'")
check(common.status_code(m, "-H 'Authorization: Bearer " .. common.NODE_A .. "'") == "403", "node token on status (ADR 0013)")
check(common.status_code(m, "-H 'Authorization: Bearer unknown'") == "401", "unknown token on status")
check(common.status_code(m, "") == "401", "no token on status")
