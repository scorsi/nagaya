-- M2, ported from nix/tests/spool-full-push.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local machine, store = dandori.machine("machine"), dandori.machine("store")
common.CA = dandori.data().ca
local N = 30000
local PAUSED = [[curl -s http://127.0.0.1:9471/metrics | grep -qx 'hikyaku_spool_paused{signal="logs"} %d']]

common.delivery(machine, store, function()
  dandori.start_all()
  store:wait_for_unit("masu.service")
  store:wait_for_unit("nisshi.service")
  machine:wait_for_unit("hikyaku.service")
  store:wait_until_succeeds(common.NISSHI .. " | grep -q agent-start")
  store:succeed("systemctl stop masu.service nisshi.service")

  common.generate(machine, "gen1", 1, N, { pad = 100 })
  machine:wait_until_succeeds(string.format(PAUSED, 1))
  machine:wait_until_succeeds(common.OWN .. [[ | grep >/dev/null '"event":"spool-full"']])

  dandori.log("masu alone: the logs backlog keeps the spool above 90 %, every push to masu says paused")
  store:succeed("systemctl start masu.service")
  store:wait_until_succeeds("ss -tln | grep -q :9472")
  store:wait_until_succeeds(common.status_cmd(9472) .. [[ | jq -e '.agents["node-a"].paused == true']], { timeout = 600 })
  store:wait_until_succeeds(common.MASU
    .. [[ | jq -s -e 'any(.service == "hikyaku" and .error == "skipped-spool-full")']], { timeout = 600 })

  dandori.log("nisshi: the backlog's push says paused, its ack empties the spool; a poller keeps every answer")
  local poll = "while :; do " .. common.status_cmd(9473) .. [[ | jq -c '.agents["node-a"].paused'; sleep 0.2; done >> /tmp/nisshi-paused]]
  local quoted = poll:gsub("'", [['\'']])
  store:succeed(string.format([[systemd-run --unit=nisshi-paused --setenv=PATH="$PATH" sh -c '%s']], quoted))
  store:succeed("systemctl start nisshi.service")
  store:wait_until_succeeds("ss -tln | grep -q :9473")
  store:wait_until_succeeds("grep -qx true /tmp/nisshi-paused", { timeout = 600 })
  store:wait_until_succeeds(common.NISSHI .. [[ | jq -s -e 'any(.event == "spool-full")']], { timeout = 600 })

  -- The acked spool holds nothing, so ingestion resumes at once: every n reaches nisshi.
  common.wait_stored(store, '"gen1"', N)
  common.check_stores(store, '"gen1"', N)
  machine:wait_until_succeeds(string.format(PAUSED, 0))
  for _, port in ipairs({ 9472, 9473 }) do
    store:wait_until_succeeds(common.status_cmd(port) .. [[ | jq -e '.agents["node-a"].paused == false']], { timeout = 120 })
  end
  common.check_own_output(machine)
end)
