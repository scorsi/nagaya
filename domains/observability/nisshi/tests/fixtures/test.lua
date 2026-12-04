-- Every record fixture through the ingestion path (ADR 0011): verdicts, reasons, index, stored
-- bytes; ported from nix/vm-tests.nix.
local dandori = require("dandori")
local common = require("common")

local m = common.start()

dandori.log("record fixtures through POST /v1/push")
m:succeed("pusher --fixtures " .. common.FIXTURES .. "/logs/records.ndjson")

common.common_checks(m)
