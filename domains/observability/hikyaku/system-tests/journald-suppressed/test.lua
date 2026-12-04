-- M1, ported from nix/tests/journald-suppressed.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local machine = dandori.machine("machine")

dandori.start_all()
machine:wait_for_unit("hikyaku.service")
machine:succeed("systemctl start flood.service")
machine:wait_until_succeeds(common.DUMP .. [[ --signal logs | jq -s 'map(select(.event == "journald-suppressed" and .unit == "flood.service" and .count > 0)) | length > 0' | grep -qx true]])
machine:wait_until_succeeds([[curl -s http://127.0.0.1:9471/metrics | grep -q 'hikyaku_journald_suppressed_lines_total{unit="flood.service"} [1-9]']])
dandori.sleep(5)
local kept = tonumber(common.dump(machine, "logs", 'map(select(.service == "flood" and .event == "tick")) | length'))
local suppressed = tonumber(common.dump(machine, "logs",
  'map(select(.event == "journald-suppressed" and .unit == "flood.service") | .count) | add'))
dandori.log(string.format("flood: kept %d, suppressed %d", kept, suppressed))
dandori.check(kept + suppressed == 5001, string.format("kept %d + suppressed %d != 5001", kept, suppressed))
