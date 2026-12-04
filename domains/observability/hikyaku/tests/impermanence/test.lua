-- M1, ported from nix/tests/impermanence.nix: see machines.nix.
local dandori = require("dandori")
local json = require("dandori.json")
local common = require("common")

local check = dandori.check
local machine = dandori.machine("machine")
local N = 20000

local function streams()
  local state = json.decode(machine:succeed("cat /var/lib/hikyaku/state.json 2>/dev/null"))
  return { logs = state.streams.logs.stream, metrics = state.streams.metrics.stream }
end

-- A clean shutdown, as on a real node (the agent saves its state when it stops), then a boot.
local function reboot()
  machine:execute("systemctl poweroff")
  dandori.retry(function()
    local ok, status = pcall(machine.execute, machine, "true", { timeout = 5 })
    return not ok or status ~= 0
  end, "the machine powered off", { timeout = 120 })
  machine:stop()
  machine:start()
  machine:wait_for_unit("hikyaku.service")
end

dandori.start_all()
machine:wait_for_unit("hikyaku.service")
common.generate(machine, "gen1", 1, N)
machine:wait_until_fails("systemctl is-active gen1.service")
common.wait_generated(machine, '"gen1"', N)
local first = streams()

reboot()
-- The cursor saved at the previous boot's stop, and what journalctl finds there now.
common.sh(machine, [[c=$(jq -r .journal_cursor /var/log/hikyaku-state-at-stop.json); echo "$c";]]
  .. [[ journalctl -o json --cursor="$c" --lines=3 | jq -c "{__CURSOR, _BOOT_ID, _SYSTEMD_UNIT, MESSAGE}"]])
local now = streams()
check(now.logs == first.logs and now.metrics == first.metrics, "same stream ids across the reboot")
common.generate(machine, "gen2", N + 1, N)
machine:wait_until_fails("systemctl is-active gen2.service")
common.wait_generated(machine, '"gen1", "gen2"', 2 * N)
common.check_exact(machine, '"gen1", "gen2"', 2 * N)
local starts = common.own_events(machine, "agent-start")
check(starts[#starts].fresh_spool == false, "the spool survived the reboot")

machine:succeed("systemctl stop hikyaku.service && rm -rf /var/lib/hikyaku/*")
reboot()
local wiped = streams()
check(wiped.logs ~= first.logs and wiped.metrics ~= first.metrics, "new stream ids after the wipe")
starts = common.own_events(machine, "agent-start")
check(starts[#starts].fresh_spool == true, "fresh spool after the wipe")
machine:wait_until_succeeds(common.DUMP
  .. [[ --signal logs | jq -s 'map(select(.event == "agent-start")) | length == 1' | grep -qx true]])
