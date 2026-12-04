-- See machines.nix.
local dandori = require("dandori")

local version = dandori.read("../../VERSION"):match("^%s*(.-)%s*$")
local out = dandori.machine("machine"):succeed("kekkai-node --version")
dandori.check(out:match("^%s*(.-)%s*$") == version, "kekkai-node --version prints " .. version, out)
