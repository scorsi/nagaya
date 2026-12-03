-- See machines.nix.
local dandori = require("dandori")
local common = require("common")

local check, trim = dandori.check, dandori.trim
local machine = dandori.machine("machine")
local data = dandori.data()
local root = "/var/lib/masu"
local day1 = root .. "/archive/node-a/2026-10-19.ndjson.zst"
local day2 = root .. "/archive/node-a/2026-10-20.ndjson.zst"
local manifest1 = root .. "/archive/node-a/2026-10-19.manifest.json"
local manifest2 = root .. "/archive/node-a/2026-10-20.manifest.json"
local read = "masu-store read --root " .. root .. " --node node-a "

---Restarts masu with its clock at ts.
---@param ts string
local function set_clock(ts)
  machine:succeed("echo MASU_TEST_NOW=" .. ts .. " > /run/masu-test.env")
  machine:succeed("systemctl restart masu.service")
  common.wait_port(machine, 9472)
end

---jq over a zstd file, its output trimmed.
---@param path string
---@param filter string
---@param opts? string
---@return string
local function zcat_jq(path, filter, opts)
  return trim(machine:succeed(string.format("zstdcat %s | jq -r %s '%s'", path, opts or "", filter)))
end

---Every line of s equals want, and there are n of them.
---@param s string
---@param want string
---@param n integer
---@return boolean
local function all_lines(s, want, n)
  local count = 0
  for line in s:gmatch("[^\n]+") do
    if line ~= want then
      return false
    end
    count = count + 1
  end
  return count == n
end

---The HTTP code of GET /v1/status with token (none if nil), the body in /root/status.json.
---@param token string?
---@return string
local function curl_status(token)
  local auth = token and ("-H 'Authorization: Bearer " .. token .. "'") or ""
  return trim(machine:succeed(string.format(
    "curl -s -o /root/status.json -w '%%{http_code}' --cacert %s/ca.pem %s https://localhost:9472/v1/status",
    data.certs, auth)))
end

dandori.start_all()
machine:wait_for_unit("multi-user.target")
set_clock("2026-10-19T23:50:00.000000000Z")

dandori.log("open day: zstdcat | jq, recv_ts of the file's day, bytes as pushed")
dandori.log(common.push(machine,
  "scenario " .. data.fixtures .. "/delivery/in-order.json --dump /root/pushed.ndjson"))
check(zcat_jq(day1, "length", "-s") == "25", "25 records on day 1")
check(all_lines(zcat_jq(day1, ".recv_ts[:10]"), "2026-10-19", 25), "recv_ts of day 1")
machine:succeed("zstdcat " .. day1 .. [[ | sed 's/,"recv_ts":"[^"]*"}$/}/' | sort > /root/stored.ndjson]]
  .. " && sort /root/pushed.ndjson | cmp - /root/stored.ndjson")
machine:fail("test -e " .. manifest1)

dandori.log("seal at start-up with a faked clock")
set_clock("2026-10-20T00:11:00.000000000Z")
machine:wait_until_succeeds("test -f " .. manifest1)
local want = trim(machine:succeed("jq -r .content_sha256 " .. manifest1))
local got = trim(machine:succeed("zstdcat " .. day1 .. " | sha256sum | cut -d' ' -f1"))
check(want == got, "content_sha256 " .. want .. " != " .. got)
machine:succeed("jq -e -f " .. data.manifest_check .. " " .. manifest1)
local size = tonumber(machine:succeed("stat -c %s " .. day1))
local raw = tonumber(machine:succeed("jq -r .uncompressed_bytes " .. manifest1))
check(size < raw / 10, string.format("sealed %d bytes for %d raw", size, raw))
check(zcat_jq(day1, "length", "-s") == "25", "25 records once sealed")
machine:succeed("zstd -t " .. day1)
machine:succeed([[curl -s http://127.0.0.1:9473/metrics | grep -x 'masu_seals_total{result="ok"} 1']])

dandori.log("next open day, read over an interval, verify")
dandori.log(common.push(machine, "scenario " .. data.continue))
check(zcat_jq(day2, "length", "-s") == "5", "5 records on day 2")
check(all_lines(zcat_jq(day2, ".recv_ts[:10]"), "2026-10-20", 5), "recv_ts of day 2")
local out = machine:succeed(read .. "--metric annai_queries_total"
  .. " --from 2026-10-19T08:15:30.000000000Z --to 2026-10-19T08:16:30.000000000Z")
check(out == '2026-10-19T08:15:30.000000000Z node-a annai annai_queries_total{proto="udp"} 30\n'
  .. '2026-10-19T08:16:00.000000000Z node-a annai annai_queries_total{proto="udp"} 40\n'
  .. '2026-10-19T08:16:30.000000000Z node-a annai annai_queries_total{proto="udp"} 50\n', "read over an interval", out)
-- Across the sealed day and the open day (seq 24–27).
out = machine:succeed(read .. "--service annai --metric annai_queries"
  .. " --from 2026-10-19T08:26:00.000000000Z --to 2026-10-19T08:27:30.000000000Z")
local values = {}
for line in out:gmatch("[^\n]+") do
  values[#values + 1] = line:match("(%S+)$")
end
check(table.concat(values, " ") == "240 250 260 270", "read across days", out)
out = machine:succeed(read .. "--raw --from 2026-10-19T08:29:00.000000000Z")
check(select(2, out:gsub("\n", "")) == 1 and out:sub(1, 7) == '{"v":1,' and out:find('"seq":30,', 1, true),
  "raw read", out)
out = machine:succeed("masu-store verify --root " .. root)
check(out:find("node-a/2026-10-19: ok (25 records)", 1, true) and out:find("node-a/2026-10-20: ok (5 records)", 1, true),
  "verify", out)

dandori.log("status for the reader, 403 for a node, 401 without a token (ADR 0010); own metrics conform")
check(curl_status(data.tokens.reader) == "200", "reader's status")
machine:succeed("jq -e -f " .. data.status_check .. " /root/status.json")
check(curl_status(data.tokens.nodeA) == "403", "a node's status")
check(curl_status("unknown-token") == "401", "an unknown token's status")
check(curl_status(nil) == "401", "status without a token")
local code = trim(machine:succeed(string.format(
  "curl -s -o /dev/null -w '%%{http_code}' --cacert %s/ca.pem"
  .. " -H 'Authorization: Bearer %s' -H 'Content-Type: application/x-protobuf'"
  .. " -H 'Content-Encoding: zstd' --data-binary @/dev/null https://localhost:9472/v1/push",
  data.certs, data.tokens.reader)))
check(code == "403", "a reader's push", code)
machine:succeed([[curl -s http://127.0.0.1:9473/metrics | grep -x 'masu_push_requests_total{code="403"} 1']])
machine:succeed("masu validate --metrics http://127.0.0.1:9473/metrics")
machine:succeed([[curl -s http://127.0.0.1:9473/metrics | grep -x 'masu_records_total{source_node="node-a"} 5']])

dandori.log("retention deletes old data, keeps manifests")
set_clock("2026-10-21T00:11:00.000000000Z")
machine:wait_until_succeeds("test -f " .. manifest2)
machine:wait_until_succeeds("test ! -e " .. day1)
machine:succeed("test -f " .. manifest1 .. " && test -f " .. day2)
machine:succeed("masu-store verify --root " .. root)

dandori.log("logs follow the schema; the unit is hardened")
local journal = "journalctl _SYSTEMD_UNIT=masu.service -o cat"
local lines = machine:succeed(journal)
check(select(2, lines:gsub("\n", "")) >= 5, "at least 5 log lines", lines)
local bad = machine:succeed(journal .. " | jq -c -f " .. data.bad_log_lines)
check(bad == "", "log lines outside the schema", bad)
local events = " " .. machine:succeed(journal .. " | jq -r .event"):gsub("%s+", " ") .. " "
for _, e in ipairs({ "serve-start", "seal", "retention-delete", "auth-failed" }) do
  check(events:find(" " .. e .. " ", 1, true), "event " .. e, events)
end
local show = machine:succeed("systemctl show masu.service -p MemoryMax -p User -p Type -p ProtectSystem -p NoNewPrivileges")
for _, p in ipairs({ "MemoryMax=134217728", "User=masu", "Type=notify", "ProtectSystem=strict", "NoNewPrivileges=yes" }) do
  check(show:find(p, 1, true), p, show)
end
check(trim(machine:succeed("ps -o user= -C masu-store")) == "masu", "masu-store runs as masu")
