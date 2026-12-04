-- M1, ported from nix/tests/kill-nine.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local machine = dandori.machine("machine")
local N = 60000

dandori.start_all()
machine:wait_for_unit("hikyaku.service")
common.generate(machine, "gen1", 1, N)
math.randomseed(os.time())
for _ = 1, 5 do
  dandori.sleep(1 + 4 * math.random())
  machine:succeed("systemctl kill -s KILL hikyaku.service")
  machine:wait_until_succeeds("systemctl is-active hikyaku.service")
end
machine:wait_until_fails("systemctl is-active gen1.service")
common.wait_generated(machine, '"gen1"', N)
common.check_exact(machine, '"gen1"', N)
local starts = common.own_events(machine, "agent-start")
dandori.check(#starts == 6, "six agent-start events, got " .. #starts)
