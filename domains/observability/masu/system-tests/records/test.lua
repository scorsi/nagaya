-- See machines.nix.
local dandori = require("dandori")
local common = require("common")

local machine = dandori.machine("machine")
dandori.start_all()
machine:wait_for_unit("masu.service")
common.wait_port(machine, 9472)
dandori.log(common.push(machine, "records " .. dandori.data().fixtures .. "/records/records.ndjson"))
