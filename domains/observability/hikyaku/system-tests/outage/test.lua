-- M2, ported from nix/tests/outage.nix: see machines.nix.
local dandori = require("dandori")
local json = require("dandori.json")
local common = require("common")

local check = dandori.check
local machine, store = dandori.machine("machine"), dandori.machine("store")
common.CA = dandori.data().ca
local N = 60000

common.delivery(machine, store, function()
  dandori.start_all()
  store:wait_for_unit("masu.service")
  store:wait_for_unit("nisshi.service")
  machine:wait_for_unit("hikyaku.service")
  store:wait_until_succeeds(common.NISSHI .. " | grep -q agent-start")
  store:wait_until_succeeds(common.MASU .. [[ | grep -q '"service":"hikyaku"']])

  store:succeed("systemctl stop masu.service nisshi.service")
  local t0 = assert(tonumber(machine:succeed("date +%s.%N 2>/dev/null")))
  -- 500 lines/s of 200 bytes of padding for the outage: ~24 MB, so a segment closes (16 MiB).
  common.generate(machine, "gen1", 1, N, { rate = 500, pad = 200 })
  dandori.sleep(120)
  machine:wait_until_fails("systemctl is-active gen1.service", { timeout = 300 })
  local t1 = assert(tonumber(machine:succeed("date +%s.%N 2>/dev/null")))
  check(common.agent_metric(machine, 'hikyaku_push_requests_total{signal="logs",code="network"}') > 0, "logs network errors")
  check(common.agent_metric(machine, 'hikyaku_push_requests_total{signal="metrics",code="network"}') > 0, "metrics network errors")
  machine:succeed("ls /var/lib/hikyaku/logs/*.ndjson.zst")
  store:succeed("systemctl start masu.service nisshi.service")

  common.wait_stored(store, '"gen1"', N)
  common.check_stores(store, '"gen1"', N)

  local after = dandori.trim(machine:succeed(string.format("date -u -d @%d +%%Y-%%m-%%dT%%H:%%M:%%S", math.floor(t1) + 1)))
  store:wait_until_succeeds(string.format([[%s | jq -s -e 'any(.service == "hikyaku" and .ts > "%s")']], common.MASU, after))
  -- The scrapes' times in seconds: whole seconds by fromdateiso8601, the fraction added.
  local scrapes = json.decode(common.stored(store, common.MASU,
    'map(select(.service == "hikyaku" and .up) | (.ts[:19] + "Z" | fromdateiso8601) + ("0." + .ts[20:29] | tonumber)) | sort'))
  local during, widest = {}, 0
  for _, s in ipairs(scrapes) do
    if s >= t0 - 2 and s <= t1 + 2 then
      during[#during + 1] = s
    end
  end
  for i = 2, #during do
    widest = math.max(widest, during[i] - during[i - 1])
  end
  dandori.log(string.format("outage %.0f s, %d scrapes of hikyaku during it, widest gap %.1f s", t1 - t0, #during, widest))
  check(scrapes[1] < t0 and scrapes[#scrapes] > t1, "scrapes before and after the outage")
  -- 1 s scrapes; a segment close (16 MiB at zstd level 7) holds the spool for a moment.
  check(widest <= 10, "widest gap " .. widest)
  check(#during >= (t1 - t0) * 0.8, "scrapes during the outage: " .. #during)

  -- Closed segments fully acked are deleted; the open segment stays.
  machine:wait_until_succeeds("! ls /var/lib/hikyaku/logs/*.ndjson.zst", { timeout = 120 })
  check(common.agent_metric(machine, 'hikyaku_push_requests_total{signal="logs",code="200"}') > 0, "logs pushed")
  common.check_own_output(machine)
end)
