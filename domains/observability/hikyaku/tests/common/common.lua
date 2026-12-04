-- Helpers of hikyaku's system tests, ported from nix/tests/common.nix's Python preludes:
-- `require("common")` from any test's script. "No loss, no duplicate" is the set of `n` being
-- exactly 1..N and `(stream, seq)` unique (ADR 0008).
local dandori = require("dandori")
local json = require("dandori.json")

local M = {}

M.DUMP = "hikyaku spool dump --spool /var/lib/hikyaku"
M.OWN = "journalctl -o cat _SYSTEMD_UNIT=hikyaku.service"
-- The stores' archives on the store machine. zstdcat's status never counts: a reader stopping
-- early (`grep -q`) kills it with SIGPIPE, and no file yet reads as empty.
M.NISSHI = "{ zstdcat /var/lib/nisshi/node-a/*.ndjson.zst 2>/dev/null || true; }"
M.MASU = "{ zstdcat /var/lib/masu/archive/node-a/*.ndjson.zst 2>/dev/null || true; }"
-- Also in common.nix.
---The test CA's path on the machines; M2 scripts set it from their data (data.nix).
---@type string
M.CA = ""
M.READER = "test-token-reader"
local ZEROS = string.rep("0", 32)
M.UNIQUE = 'map(.stream + ":" + (.seq | tostring)) | length == (unique | length)'
-- The agent's streams hold seq 1..max exactly (nisshi's own seq-gap records excluded).
M.DENSE = 'map(select(.stream != "' .. ZEROS .. '")) | group_by(.stream) | all(map(.seq) | sort == [range(1; length + 1)])'

---jq over the spool dump of a signal, slurped; its compact output, trimmed.
---@param m Machine
---@param signal string "logs" or "metrics"
---@param jq string
---@return string
function M.dump(m, signal, jq)
  return dandori.trim(m:succeed(string.format("%s --signal %s | jq -s -c '%s'", M.DUMP, signal, jq)))
end

---jq over a store's archive (NISSHI or MASU), slurped, on the store machine.
---@param store Machine
---@param cmd string
---@param jq string
---@return string
function M.stored(store, cmd, jq)
  return dandori.trim(store:succeed(string.format("%s | jq -s -c '%s'", cmd, jq)))
end

---Starts the generator as a transient unit: lines n = start .. start + count - 1.
---@param m Machine
---@param unit string
---@param start integer
---@param count integer
---@param opts? { rate?: integer, pad?: integer } rate 0 = unbounded (default 2000/s)
function M.generate(m, unit, start, count, opts)
  opts = opts or {}
  m:succeed(string.format("systemd-run --unit=%s gen %d %d %d %d", unit, start, count, opts.rate or 2000, opts.pad or 0))
end

---Diagnostics only: runs cmd, never fails, logs what it got.
---@param m Machine
---@param cmd string
---@return string
function M.sh(m, cmd)
  local status, out = m:execute(cmd)
  dandori.log(string.format("%s$ %s  [exit %d]\n%s", m:name(), cmd, status, out))
  return out
end

-- Ranges [a, b] of consecutive values in a sorted list.
local function ranges(values)
  table.sort(values)
  local out = {}
  for _, x in ipairs(values) do
    if #out > 0 and x == out[#out][2] + 1 then
      out[#out][2] = x
    else
      out[#out + 1] = { x, x }
    end
  end
  return out
end

local function describe(rs)
  local total, parts = 0, {}
  for i, r in ipairs(rs) do
    total = total + r[2] - r[1] + 1
    if i <= 20 then
      parts[#parts + 1] = r[1] .. "-" .. r[2]
    end
  end
  return string.format("%d in %d ranges: %s", total, #rs, table.concat(parts, " "))
end

---On failure: counts, missing and duplicate `n` ranges, the agent's events, state, segments,
---journald's own counts and the agent's metrics.
---@param m Machine
---@param services string a jq list's items, such as '"gen1", "gen2"'
---@param n integer
function M.diagnose(m, services, n)
  dandori.log("=== diagnose ===")
  local ns = json.decode(m:succeed(string.format(
    "%s --signal logs | jq -s -c 'map(select(.service | IN(%s)) | .n)'", M.DUMP, services)))
  local counts, distinct = {}, 0
  for _, x in ipairs(ns) do
    if not counts[x] then
      distinct = distinct + 1
    end
    counts[x] = (counts[x] or 0) + 1
  end
  local missing, dups = {}, {}
  for x = 1, n do
    if not counts[x] then
      missing[#missing + 1] = x
    end
  end
  for x, c in pairs(counts) do
    if c > 1 then
      dups[#dups + 1] = x
    end
  end
  dandori.log(string.format("spooled %d, distinct %d, expected %d", #ns, distinct, n))
  dandori.log("missing " .. describe(ranges(missing)))
  dandori.log("duplicated " .. describe(ranges(dups)))
  local brief = "{seq, ts, service, event, n, from_ts, to_ts, fresh_spool, err}"
  M.sh(m, string.format([[%s --signal logs | jq -c 'select(.service == "hikyaku" and .event != "heartbeat") | %s']], M.DUMP, brief))
  M.sh(m, M.DUMP .. " --signal logs | jq -s -c 'map(.seq) as $s | [length, $s[0], $s[-1]]'")
  M.sh(m, "journalctl -o cat MESSAGE_ID=a596d6fe7bfa4994828e72309e95d61e")
  M.sh(m, M.OWN .. [[ | grep -v '"event":"heartbeat"' | tail -n 40]])
  M.sh(m, "systemctl show hikyaku.service -p NRestarts -p ActiveState -p SubState -p Result -p MemoryPeak")
  M.sh(m, "cat /var/lib/hikyaku/state.json")
  M.sh(m, "ls -la /var/lib/hikyaku/logs /var/lib/hikyaku/metrics; du -sb /var/lib/hikyaku")
  M.sh(m, "curl -s http://127.0.0.1:9471/metrics | grep -v '^#'")
  dandori.log("=== end diagnose ===")
end

---Waits until the spool holds n lines of services; diagnoses on timeout.
---@param m Machine
---@param services string
---@param n integer
function M.wait_generated(m, services, n)
  local ok, err = pcall(m.wait_until_succeeds, m, string.format(
    "%s --signal logs | jq -s 'map(select(.service | IN(%s)) | .n) | length == %d' | grep -qx true",
    M.DUMP, services, n), { timeout = 600 })
  if not ok then
    M.diagnose(m, services, n)
    error(err, 2)
  end
end

---The spool holds every n of services exactly once, seq dense from 1, no journal-gap.
---@param m Machine
---@param services string
---@param n integer
function M.check_exact(m, services, n)
  local checks = {
    { "n exactly 1..N", string.format("map(select(.service | IN(%s)) | .n) | sort == [range(1; %d + 1)]", services, n) },
    { "(stream, seq) unique", M.UNIQUE },
    { "seq dense from 1", "map(.seq) == [range(1; length + 1)]" },
    { "no journal-gap", 'map(.event) | index("journal-gap") == null' },
  }
  local failed = {}
  for _, c in ipairs(checks) do
    if M.dump(m, "logs", c[2]) ~= "true" then
      failed[#failed + 1] = c[1]
    end
  end
  if #failed > 0 then
    M.diagnose(m, services, n)
  end
  dandori.check(#failed == 0, "spool checks failed: " .. table.concat(failed, ", "))
end

---The agent's own journal events named event, decoded.
---@param m Machine
---@param event string
---@return table[]
function M.own_events(m, event)
  return json.decode(m:succeed(string.format([[%s | jq -s -c 'map(select(.event == "%s"))']], M.OWN, event)))
end

---A sample's value in a Prometheus exposition, 0 when absent.
---@param text string
---@param sample string the metric with its labels, such as 'x_total{code="200"}'
---@return number
function M.metric(text, sample)
  for line in text:gmatch("[^\n]+") do
    if line:sub(1, #sample + 1) == sample .. " " then
      return tonumber(line:match("(%S+)$")) or 0
    end
  end
  return 0
end

---A sample of the agent's own /metrics.
---@param m Machine
---@param sample string
---@return number
function M.agent_metric(m, sample)
  return M.metric(m:succeed("curl -s http://127.0.0.1:9471/metrics"), sample)
end

---The agent's journal passes nisshi's schema, its /metrics masu's convention.
---@param m Machine
function M.check_own_output(m)
  m:succeed(M.OWN .. " | nisshi validate --logs")
  m:succeed("masu validate --metrics http://127.0.0.1:9471/metrics")
end

---The command reading a store's /v1/status with the reader token, from the store machine.
---@param port integer
---@return string
function M.status_cmd(port)
  return string.format(
    "curl -sS --max-time 20 --cacert %s --resolve store.example.org:%d:127.0.0.1 -H 'Authorization: Bearer %s' https://store.example.org:%d/v1/status",
    M.CA, port, M.READER, port)
end

---Every push request a store answered, whatever the code (its /metrics on loopback).
---@param store Machine
---@param port integer
---@return number
function M.store_pushes(store, port)
  local total = 0
  for line in store:succeed("curl -s http://127.0.0.1:" .. port .. "/metrics"):gmatch("[^\n]+") do
    if line:find("_push_requests_total{", 1, true) then
      total = total + (tonumber(line:match("(%S+)$")) or 0)
    end
  end
  return total
end

---Waits until nisshi holds at least n lines of services.
---@param store Machine
---@param services string
---@param n integer
---@param timeout? number seconds, 900 by default
function M.wait_stored(store, services, n, timeout)
  store:wait_until_succeeds(string.format(
    "%s | jq -s 'map(select(.service | IN(%s)) | .n) | length >= %d' | grep -qx true", M.NISSHI, services, n),
    { timeout = timeout or 900 })
end

---Both stores hold every n of services once, unique and dense agent streams, no journal-gap.
---@param store Machine
---@param services string
---@param n integer
function M.check_stores(store, services, n)
  local checks = {
    { "nisshi: n exactly 1..N", M.NISSHI, string.format("map(select(.service | IN(%s)) | .n) | sort == [range(1; %d + 1)]", services, n) },
    { "nisshi: (stream, seq) unique", M.NISSHI, M.UNIQUE },
    { "nisshi: agent stream dense", M.NISSHI, M.DENSE },
    { "nisshi: no journal-gap", M.NISSHI, 'map(.event) | index("journal-gap") == null' },
    { "masu: (stream, seq) unique", M.MASU, M.UNIQUE },
    { "masu: agent stream dense", M.MASU, M.DENSE },
  }
  local failed = {}
  for _, c in ipairs(checks) do
    if M.stored(store, c[2], c[3]) ~= "true" then
      failed[#failed + 1] = c[1]
    end
  end
  dandori.check(#failed == 0, "store checks failed: " .. table.concat(failed, ", "))
end

---On an M2 failure: the agent's view (journal, push errors, counters, state, network) and each
---store's (journal, counters, /v1/status), run by `delivery`'s error handler.
---@param m Machine
---@param store Machine
function M.diagnose_delivery(m, store)
  dandori.log("=== diagnose delivery ===")
  M.sh(m, M.OWN .. [[ | grep -v '"event":"heartbeat"' | tail -n 80]])
  M.sh(m, M.OWN .. [[ | jq -R -r 'fromjson? | select(.event == "push-error") | [.signal, .code, .err] | @tsv' | sort | uniq -c]])
  M.sh(m, "systemctl show hikyaku.service -p ActiveState -p SubState -p NRestarts -p ExecMainStatus -p MemoryPeak")
  M.sh(m, "curl -s http://127.0.0.1:9471/metrics | grep -v '^#'")
  M.sh(m, "head -c 4000 /var/lib/hikyaku/state.json")
  M.sh(m, "ls -la /var/lib/hikyaku /var/lib/hikyaku/logs /var/lib/hikyaku/metrics")
  M.sh(m, "ip -br addr; ip route; ss -tn")
  M.sh(store, "journalctl -u masu -u nisshi -u 'fakestore-*' -n 80 -o cat")
  M.sh(store, "curl -s http://127.0.0.1:9474/metrics http://127.0.0.1:9475/metrics | grep -v '^#'")
  for _, port in ipairs({ 9472, 9473 }) do
    M.sh(store, M.status_cmd(port))
  end
  M.sh(store, "ss -tln; ls -laR /var/lib/nisshi /var/lib/masu | head -n 60")
  M.sh(store, M.NISSHI .. " | jq -s -c 'group_by(.service) | map([.[0].service, length])'")
  M.sh(store, M.MASU .. " | jq -s -c 'group_by(.service) | map([.[0].service, length])'")
  dandori.log("=== end diagnose delivery ===")
end

---Runs an M2 script: diagnose_delivery() on failure, then the failure itself.
---@param m Machine
---@param store Machine
---@param script fun()
function M.delivery(m, store, script)
  local ok, err = xpcall(script, debug.traceback)
  if not ok then
    pcall(M.diagnose_delivery, m, store)
    error(err, 0)
  end
end

return M
