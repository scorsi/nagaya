-- M1, ported from nix/tests/spool-format.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check = dandori.check
local machine = dandori.machine("machine")
local N = 10000 -- 10000 × 2 KiB > 16 MiB: at least one segment closes

dandori.start_all()
machine:wait_for_unit("hikyaku.service")
common.generate(machine, "gen1", 1, N, { rate = 0, pad = 2048 })
machine:wait_until_succeeds("ls /var/lib/hikyaku/logs/*.ndjson.zst")
machine:wait_until_fails("systemctl is-active gen1.service")
common.wait_generated(machine, '"gen1"', N)
common.check_exact(machine, '"gen1"', N)

-- One command: an own event (heartbeat) between two counts would skew them.
local out = machine:succeed("echo $(zstdcat /var/lib/hikyaku/logs/*.ndjson.zst | jq -c .seq | wc -l)"
  .. " $(jq -c .seq /var/lib/hikyaku/logs/open.ndjson | wc -l)"
  .. " $(" .. common.DUMP .. " --signal logs | wc -l)")
local closed, open, total = out:match("(%d+) (%d+) (%d+)")
closed, open, total = tonumber(closed), tonumber(open), tonumber(total)
dandori.log(string.format("closed %d records, open %d records", closed, open))
check(closed > 0 and closed + open == total, "closed + open == total", out)
out = dandori.trim(machine:succeed("(zstdcat /var/lib/hikyaku/logs/*.ndjson.zst; cat /var/lib/hikyaku/logs/open.ndjson)"
  .. " | jq -s 'map(.seq) == [range(1; length + 1)]'"))
check(out == "true", "every seq once across segments", out)
-- Segment names: zero-padded first-last, lexical order = seq order.
machine:succeed([[ls /var/lib/hikyaku/logs/ | grep -E '^[0-9]{20}-[0-9]{20}\.ndjson\.zst$']])
