-- v0.5 acceptance, ported from nix/tests/relay-upgrade.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check = dandori.check
local keys = common.keys()
local A, B = keys.a.public, keys.b.public
local A4, B4 = "10.77.0.1", "10.77.0.2"

local lighthouse = dandori.machine("lighthouse")
local routera, routerb = dandori.machine("routera"), dandori.machine("routerb")
local a, b = dandori.machine("a"), dandori.machine("b")

common.boot(lighthouse, routera, routerb, a, b)
lighthouse:wait_for_unit("kekkai-lighthouse.service")
lighthouse:wait_for_unit("kekkai-relay.service")
for _, m in ipairs({ a, b }) do
  m:wait_for_unit("kekkai-node.service")
  m:wait_until_succeeds([[kekkai status --json | jq -e '.lighthouses[0].state == "SESSION_STATE_CONNECTED"]]
    .. [[ and .relays[0].state == "SESSION_STATE_CONNECTED"']], { timeout = 60 })
end

dandori.log("relayed behind symmetric NATs")
a:succeed("ping -c 1 -W 8 " .. B4)
a:wait_until_succeeds(common.jq_peer(B, [[.path == "PATH_RELAYED"]]), { timeout = 10 })
b:wait_until_succeeds(common.jq_peer(A, [[.path == "PATH_RELAYED"]]), { timeout = 10 })

dandori.log("cone NATs: both direct within 90 s")
-- Traffic keeps flowing over the relay meanwhile; it is not needed for the retry.
a:succeed("ping -i 0.5 -W 1 " .. B4 .. " >/dev/null 2>&1 &")
for _, case in ipairs({ { routera, "10.1.0.0" }, { routerb, "10.2.0.0" } }) do
  case[1]:succeed("nft flush chain ip nat postrouting"
    .. " && nft add rule ip nat postrouting ip saddr " .. case[2] .. "/24 oifname eth1 masquerade"
    .. " && conntrack -F")
end
local switched = dandori.now()
local direct = [[.path == "PATH_DIRECT"]]
a:wait_until_succeeds(common.jq_peer(B, direct), { timeout = 90 })
local left = math.max(1, math.floor(90 - (dandori.now() - switched)))
b:wait_until_succeeds(common.jq_peer(A, direct), { timeout = left })
local p, text = common.peer(a, B)
check(p.endpoint:find("192.0.2.2:", 1, true) == 1, "a reaches b at its NAT", text)
p, text = common.peer(b, A)
check(p.endpoint:find("192.0.2.1:", 1, true) == 1, "b reaches a at its NAT", text)
a:succeed("pkill ping")
local out = b:succeed("ping -c 3 -W 2 " .. A4)
check(out:find(" 0% packet loss", 1, true), "b pings a directly", out)
