local dandori = require("dandori")
local helpers = require("helpers")

dandori.start_all()
helpers.all_up()

local a, b = dandori.machine("a"), dandori.machine("b")
assert(a:succeed("cat /etc/hostname"):match("^a"), "a's hostname")
a:wait_until_succeeds("ping -c 1 -W 1 192.168.1.2", { timeout = 60 })
b:succeed("ping -c 1 -W 1 192.168.1.1")
a:fail("ping -c 1 -W 1 192.168.1.9")
dandori.log("a and b see each other")
