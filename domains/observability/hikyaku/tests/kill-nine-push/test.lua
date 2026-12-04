-- M2, ported from nix/tests/kill-nine-push.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local machine, store = dandori.machine("machine"), dandori.machine("store")
common.CA = dandori.data().ca
local N = 60000

common.delivery(machine, store, function()
  dandori.start_all()
  store:wait_for_unit("masu.service")
  store:wait_for_unit("nisshi.service")
  machine:wait_for_unit("hikyaku.service")
  store:wait_until_succeeds(common.NISSHI .. " | grep -q agent-start")
  common.generate(machine, "gen1", 1, N)
  math.randomseed(os.time())
  for _ = 1, 5 do
    dandori.sleep(1 + 4 * math.random())
    machine:succeed("systemctl kill -s KILL hikyaku.service")
    machine:wait_until_succeeds("systemctl is-active hikyaku.service")
  end
  machine:wait_until_fails("systemctl is-active gen1.service", { timeout = 300 })
  common.wait_stored(store, '"gen1"', N)
  common.check_stores(store, '"gen1"', N)
  store:wait_until_succeeds(common.NISSHI
    .. [[ | jq -s 'map(select(.event == "agent-start")) | length' | grep -qx 6]])
  common.check_own_output(machine)
end)
