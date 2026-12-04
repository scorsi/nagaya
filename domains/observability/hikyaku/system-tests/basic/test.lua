-- M1, ported from nix/tests/basic.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check = dandori.check
local machine = dandori.machine("machine")
local function dump(jq) return common.dump(machine, "logs", jq) end

dandori.start_all()
machine:wait_for_unit("hikyaku.service")
machine:succeed("systemctl start badlines.service")
machine:wait_until_succeeds(common.DUMP
  .. [[ --signal logs | jq -s 'map(select(.service == "badlines")) | length == 4' | grep -qx true]])
local out = dump('map(select(.service == "badlines" and .event == "unparsed") | .reason) | sort')
check(out == '["missing-field:ts","reserved-field:node"]', "unparsed reasons", out)
out = dump('map(select(.service == "badlines" and .event == "line") | .msg)')
check(out == '["plain third-party line"]', "third-party line", out)
out = dump('map(select(.service == "badlines" and .event == "kept") | .n)')
check(out == "[1]", "kept line", out)
check(dump('map(select(.service == "badlines")) | all(.source == "journald")') == "true", "source journald")
local starts = common.own_events(machine, "agent-start")
check(starts[#starts].fresh_spool == true, "fresh spool at the first start")
check(dump('map(select(.event == "agent-start")) | length') == "1", "one agent-start")

dandori.log("the agent's own journal passes nisshi's validator, its /metrics masu's")
common.check_own_output(machine)

dandori.log("idle RSS (ADR 0002: decides on reading journald directly), in the test log")
dandori.sleep(30)
local pid = "$(systemctl show -p MainPID --value hikyaku.service)"
local rss = dandori.trim(machine:succeed("ps -o rss= -p " .. pid))
local cgroup = dandori.trim(machine:succeed("systemctl show -p MemoryCurrent --value hikyaku.service"))
dandori.log(string.format("RSS idle: hikyaku %s KiB, cgroup (journalctl included) %s bytes", rss, cgroup))
dandori.log(machine:succeed("ps -o pid,rss,comm --ppid " .. pid))
