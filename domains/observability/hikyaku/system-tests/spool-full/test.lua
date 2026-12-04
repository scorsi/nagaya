-- M1, ported from nix/tests/spool-full.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check = dandori.check
local machine = dandori.machine("machine")
local N = 30000
local PAUSED = [[curl -s http://127.0.0.1:9471/metrics | grep -qx 'hikyaku_spool_paused{signal="logs"} %d']]

dandori.start_all()
machine:wait_for_unit("hikyaku.service")
common.generate(machine, "gen1", 1, N, { pad = 100 })
machine:wait_until_succeeds(string.format(PAUSED, 1))
machine:wait_until_succeeds(common.OWN .. [[ | grep -q '"event":"spool-full"']])
local ok, err = pcall(machine.wait_until_succeeds, machine, common.DUMP
  .. [[ --signal metrics | jq -s 'map(select(.error == "skipped-spool-full")) | length > 0' | grep -qx true]],
  { timeout = 120 })
if not ok then
  common.sh(machine, common.DUMP .. " --signal metrics | jq -c '{seq, ts, service, up, error}' | tail -n 5")
  common.diagnose(machine, '"gen1"', N)
  error(err, 0)
end
-- The spool-full event is in the logs stream too, from the reserve (ADR 0003, 0004).
check(tonumber(common.dump(machine, "logs", 'map(select(.event == "spool-full")) | length')) >= 1, "spool-full spooled")
machine:wait_until_fails("systemctl is-active gen1.service")
local in_journal = tonumber(dandori.trim(machine:succeed("journalctl -o cat _SYSTEMD_UNIT=gen1.service | wc -l")))
if in_journal ~= N then
  common.sh(machine, "journalctl -o cat MESSAGE_ID=a596d6fe7bfa4994828e72309e95d61e")
end
check(in_journal == N, string.format("journald holds %d gen1 lines, expected %d", in_journal, N))
local spooled = tonumber(common.dump(machine, "logs", 'map(select(.service == "gen1")) | length'))
check(spooled > 0 and spooled < N, "spooled " .. spooled)
-- Batches are sized by the room left before 99 %: ingestion overshoots by one record, own
-- events stop at the limit; the margin covers state.json and the directories (du -b).
local size = tonumber(dandori.trim(machine:succeed("du -sb /var/lib/hikyaku | cut -f1")))
check(size <= 2097152 + 64 * 1024, "spool size " .. size)

machine:succeed("/run/current-system/specialisation/big/bin/switch-to-configuration test")
machine:wait_for_unit("hikyaku.service")
machine:wait_until_succeeds(common.OWN .. [[ | grep -q '"event":"spool-resumed"']])
common.wait_generated(machine, '"gen1"', N)
common.check_exact(machine, '"gen1"', N)
machine:succeed(string.format(PAUSED, 0))
