-- See machines.nix.
local dandori = require("dandori")
local common = require("common")

local machine = dandori.machine("machine")
local data = dandori.data()

---Stops masu, empties its archive and starts it again.
local function reset()
  machine:succeed("systemctl stop masu.service")
  machine:succeed("rm -rf /var/lib/masu/*")
  machine:succeed("systemctl start masu.service")
  common.wait_port(machine, 9472)
end

dandori.start_all()
machine:wait_for_unit("masu.service")
common.wait_port(machine, 9472)

for _, scenario in ipairs(data.scenarios) do
  dandori.log(scenario)
  reset()
  dandori.log(common.push(machine, "scenario " .. data.fixtures .. "/delivery/" .. scenario))
  if scenario == "disk-full.json" then
    dandori.log(machine:succeed("masu-store verify --root /var/lib/masu"))
    -- One call: a loop would only report the last file's status.
    machine:succeed("zstd -t /var/lib/masu/archive/*/*.ndjson.zst")
  end
end
