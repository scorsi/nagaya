-- M2, ported from nix/tests/auth.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")

local check = dandori.check
local machine, store = dandori.machine("machine"), dandori.machine("store")
common.CA = dandori.data().ca
local COUNT = [[curl -s http://127.0.0.1:9471/metrics | grep -q%s 'hikyaku_push_requests_total{signal="%s",code="%s"} %s']]

local function switch(name)
  local starts = #common.own_events(machine, "agent-start")
  -- After a switch, /run/current-system is the specialisation, which has none of its own.
  machine:succeed("/run/booted-system/specialisation/" .. name .. "/bin/switch-to-configuration test")
  machine:wait_until_succeeds(string.format([[test $(%s | grep -c '"event":"agent-start"') -gt %d]], common.OWN, starts))
end

local function nothing_stored()
  store:succeed("! ls /var/lib/nisshi/node-a && ! ls /var/lib/masu/archive/node-a")
end

local function errors(text)
  local out = {}
  for _, e in ipairs(common.own_events(machine, "push-error")) do
    if (e.err or ""):find(text, 1, true) then
      out[#out + 1] = e
    end
  end
  return out
end

common.delivery(machine, store, function()
  dandori.start_all()
  store:wait_for_unit("masu.service")
  store:wait_for_unit("nisshi.service")
  machine:wait_for_unit("hikyaku.service")

  dandori.log("unknown token: 401, retried every 5 minutes, nothing stored")
  for _, signal in ipairs({ "logs", "metrics" }) do
    machine:wait_until_succeeds(string.format(COUNT, "x", signal, "401", "1"))
  end
  local e401 = errors("http-401")
  local all401 = #e401 > 0
  for _, e in ipairs(e401) do
    all401 = all401 and e.level == "error" and e.code == "401"
  end
  check(all401, "401 push-error events at level error")
  check(common.metric(store:succeed("curl -s http://127.0.0.1:9475/metrics"), 'masu_push_requests_total{code="401"}') >= 1, "masu answered 401")
  check(common.metric(store:succeed("curl -s http://127.0.0.1:9474/metrics"), 'nisshi_push_requests_total{code="401"}') >= 1, "nisshi answered 401")
  nothing_stored()
  check(tonumber(common.dump(machine, "logs", 'map(select(.event == "agent-start")) | length')) == 1, "one agent-start")
  check(common.agent_metric(machine, 'hikyaku_unacked_records{signal="metrics"}') > 0, "metrics still spooled")
  -- The stopped stream retries after 5 minutes: the counter grows, still nothing stored.
  machine:wait_until_succeeds(string.format(COUNT, "x", "logs", "401", "2"), { timeout = 420 })
  nothing_stored()

  dandori.log("another node's token: 400 node-mismatch, nothing stored")
  switch("othernode")
  for _, signal in ipairs({ "logs", "metrics" }) do
    machine:wait_until_succeeds(string.format(COUNT, "x", signal, "400", "1"))
  end
  local signals = {}
  for _, e in ipairs(common.own_events(machine, "push-error")) do
    if e.err == "node-mismatch" then
      signals[#signals + 1] = e.signal
    end
  end
  table.sort(signals)
  check(table.concat(signals, ",") == "logs,metrics", "node-mismatch on both signals: " .. table.concat(signals, ","))
  nothing_stored()

  dandori.log("ca_file pinned to another certificate: no request sent, error event")
  local before = common.store_pushes(store, 9475) .. "/" .. common.store_pushes(store, 9474)
  switch("wrongca")
  machine:wait_until_succeeds(string.format(COUNT, "", "logs", "network", "[2-9]"))
  local tls = errors("invalid peer certificate")
  local alltls = #tls > 0
  for _, e in ipairs(tls) do
    alltls = alltls and e.level == "error"
  end
  check(alltls, "TLS errors at level error")
  dandori.sleep(5)
  local after = common.store_pushes(store, 9475) .. "/" .. common.store_pushes(store, 9474)
  check(after == before, "no request reached the stores: " .. before .. " then " .. after)
  nothing_stored()

  dandori.log("the right token: everything spooled meanwhile is delivered")
  switch("good")
  store:wait_until_succeeds(common.NISSHI .. [[ | jq -s 'map(select(.event == "agent-start")) | length' | grep -qx 4]])
  common.check_stores(store, '"none"', 0)
  -- Records of every phase, the first included: nothing was dropped while refused.
  local codes = common.stored(store, common.NISSHI, 'map(select(.event == "push-error") | .code) | unique')
  check(codes == '["400","401","network"]', "push errors of every phase stored", codes)
  common.check_own_output(machine)
end)
