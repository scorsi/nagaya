-- M1, ported from nix/tests/scrapes.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check = dandori.check
local machine = dandori.machine("machine")

dandori.start_all()
machine:wait_for_unit("hikyaku.service")
machine:wait_for_unit("pages.service")
for _, case in ipairs({ { "big", "series-limit" }, { "huge", "body-too-large" }, { "absent", "http-404" } }) do
  machine:wait_until_succeeds(string.format(
    [[%s --signal metrics | jq -s 'map(select(.service == "%s" and .up == false and .error == "%s")) | length > 0' | grep -qx true]],
    common.DUMP, case[1], case[2]))
end
machine:wait_until_succeeds(common.DUMP .. [[ --signal metrics | jq -s 'map(select(.service == "hikyaku" and .up == true and (.body | contains("hikyaku_build_info")))) | length > 0' | grep -qx true]])
check(common.dump(machine, "metrics", 'map(select(.service == "big" or .service == "huge") | has("body")) | any') == "false",
  "no body kept for refused scrapes")
check(common.dump(machine, "metrics", common.UNIQUE) == "true", "(stream, seq) unique")
machine:succeed([[curl -s http://127.0.0.1:9471/metrics | grep -q 'hikyaku_scrapes_total{target="big",result="series-limit"} [1-9]']])
machine:succeed("masu validate --metrics http://127.0.0.1:9471/metrics")
