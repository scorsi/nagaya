-- M2, ported from nix/tests/rejected.nix: see machines.nix.
local dandori = require("dandori")
local json = require("dandori.json")
local common = require("common")

local check = dandori.check
local machine, store = dandori.machine("machine"), dandori.machine("store")
common.CA = dandori.data().ca
local FS = "/var/lib/fakestore"

local function mode(name, value)
  store:succeed(string.format("echo %s > %s/%s/mode", value, FS, name))
end

local function lines(text)
  local out = {}
  for line in text:gmatch("[^\n]+") do
    out[#out + 1] = json.decode(line)
  end
  return out
end

local function refused(name)
  local _, out = store:execute(string.format("cat %s/%s/refused.ndjson 2>/dev/null", FS, name))
  return lines(out)
end

local function requests(name)
  return lines(store:succeed(string.format("cat %s/%s/requests.ndjson 2>/dev/null", FS, name)))
end

local function wait_refused(name, count)
  store:wait_until_succeeds(string.format("test $(wc -l < %s/%s/refused.ndjson) -ge %d", FS, name, count))
  return refused(name)[count]
end

local function replacements()
  return json.decode(machine:succeed("jq -c '.replacements.logs // {}' /var/lib/hikyaku/state.json 2>/dev/null"))
end

local function wait_replaced(cmd, stream, r, select)
  store:wait_until_succeeds(string.format(
    [[%s | jq -s -e 'any(.stream == "%s" and .seq == %d and .raw_b64 == "%s" and %s)']],
    cmd, stream, r.seq, r.b64, select), { timeout = 300 })
end

local function stream_of(signal)
  return dandori.trim(machine:succeed("jq -r .streams." .. signal .. ".stream /var/lib/hikyaku/state.json 2>/dev/null"))
end

local function rejected_events(seq)
  local n = 0
  for _, e in ipairs(common.own_events(machine, "record-rejected")) do
    if e.rejected_seq == seq then
      n = n + 1
    end
  end
  return n
end

common.delivery(machine, store, function()
  dandori.start_all()
  for _, unit in ipairs({ "masu", "nisshi", "fakestore-masu", "fakestore-nisshi" }) do
    store:wait_for_unit(unit .. ".service")
  end
  machine:wait_for_unit("hikyaku.service")
  store:wait_until_succeeds(common.NISSHI .. " | grep -q agent-start")
  local logs, metrics = stream_of("logs"), stream_of("metrics")

  dandori.log("one refused record per signal: replaced, the stream continues")
  mode("nisshi", "refuse-once")
  mode("masu", "refuse-once")
  machine:succeed("systemctl start marker-target.service marker.service")
  local r_logs, r_metrics = wait_refused("nisshi", 1), wait_refused("masu", 1)
  wait_replaced(common.NISSHI, logs, r_logs,
    '.event == "rejected" and .level == "error" and .err == "test-refused" and .service == "marker"')
  wait_replaced(common.MASU, metrics, r_metrics,
    '.up == false and .error == "rejected:test-refused" and .service == "marker"')
  local tag = dandori.trim(machine:succeed("echo " .. r_logs.b64 .. " | base64 -d | jq -r .tag"))
  check(tag == "refuse-me", "the refused log record is the marked line", tag)
  check(common.stored(store, common.NISSHI, 'map(select(.tag == "refuse-me")) | length') == "0", "the marked line not stored")
  for _, signal in ipairs({ "logs", "metrics" }) do
    local v = common.agent_metric(machine, string.format('hikyaku_rejected_records_total{signal="%s",reason="test-refused"}', signal))
    check(v == 1, signal .. " rejected records counted once: " .. v)
  end
  local events = {}
  for _, e in ipairs(common.own_events(machine, "record-rejected")) do
    events[#events + 1] = e.signal .. ":" .. e.rejected_seq
  end
  table.sort(events)
  local want = { "logs:" .. r_logs.seq, "metrics:" .. r_metrics.seq }
  table.sort(want)
  check(table.concat(events, " ") == table.concat(want, " "), "record-rejected events: " .. table.concat(events, " "))
  common.generate(machine, "gen1", 1, 1000)
  common.wait_stored(store, '"gen1"', 1000)

  dandori.log("restart between the refusal and the resend keeps the replacement")
  mode("nisshi", "refuse-once-then-down")
  machine:succeed("systemctl start marker.service")
  local r = wait_refused("nisshi", 2)
  machine:wait_until_succeeds(string.format([[jq -e '.replacements.logs | has("%d")' /var/lib/hikyaku/state.json]], r.seq))
  machine:succeed("systemctl kill -s KILL hikyaku.service")
  machine:wait_until_succeeds("systemctl is-active hikyaku.service")
  check(replacements()[tostring(r.seq)] ~= nil, "the replacement survived the kill")
  mode("nisshi", "pass")
  wait_replaced(common.NISSHI, logs, r, '.event == "rejected"')
  check(common.stored(store, common.NISSHI, 'map(select(.tag == "refuse-me")) | length') == "0", "the marked line not stored")
  -- Refused once: after the restart the replacement, not the record, was sent.
  check(rejected_events(r.seq) == 1, "one record-rejected for seq " .. r.seq)
  check(#refused("nisshi") == 2, "two refusals so far")
  machine:wait_until_succeeds("jq -e '.replacements.logs == {}' /var/lib/hikyaku/state.json")

  dandori.log("a refused replacement stops the stream, retried after 5 minutes")
  mode("nisshi", "refuse-replacements")
  machine:succeed("systemctl start marker.service")
  r = wait_refused("nisshi", 3)
  local guard = wait_refused("nisshi", 4)
  check(guard.seq == r.seq, "the replacement of the same seq refused")
  machine:wait_until_succeeds(common.OWN .. [[ | grep >/dev/null '"event":"replacement-rejected"']])
  dandori.sleep(1) -- the proxy logs a request once it has answered it
  local stopped = #requests("nisshi")
  -- The logs stream sends nothing meanwhile; metrics keep flowing.
  local masu_before = #requests("masu")
  dandori.sleep(240)
  check(#requests("nisshi") == stopped, "no push to nisshi while stopped")
  check(#requests("masu") > masu_before, "metrics kept flowing")
  mode("nisshi", "pass")
  wait_replaced(common.NISSHI, logs, r, '.event == "rejected"')
  local retry = requests("nisshi")[stopped + 1]
  local waited = retry.t - guard.t
  dandori.log(string.format("the stopped stream retried after %.1f s", waited))
  check(waited >= 295 and waited <= 330, "retried after " .. waited .. " s")
  check(retry.code == 200, "the retry accepted: " .. retry.code)
  common.check_stores(store, '"gen1"', 1000)
  common.check_own_output(machine)
end)
