-- See machines.nix.
local dandori = require("dandori")
local json = require("dandori.json")
local common = require("common")

local check, trim, quote = dandori.check, dandori.trim, common.quote
local machine, client = dandori.machine("machine"), dandori.machine("client")
local data = dandori.data()

---@class QueryOptions
---@field token? string|false the bearer token, the reader's by default; false for none
---@field body? string
---@field content? string
---@field path? string
---@field method? string
---@field expect? boolean asks for the header decision first (Expect: 100-continue)

---The HTTP code of a request to masu-query, the body in /root/query-response.
---@param o? QueryOptions
---@return string
local function query(o)
  o = o or {}
  local token = o.token == nil and data.tokens.reader or o.token
  local auth = token and ("-H 'Authorization: Bearer " .. token .. "'") or ""
  return trim(machine:succeed(string.format(
    "curl -sS --max-time 15 --cacert %s/ca.pem -o /root/query-response -w '%%{http_code}' "
    .. "-X %s -H 'Content-Type: %s' -H 'Accept: application/json' %s %s "
    .. "--data-binary @%s https://localhost:9474%s",
    data.certs, o.method or "POST", o.content or "application/json", auth,
    o.expect and "-H 'Expect: 100-continue'" or "", o.body or data.request, o.path or "/v1/query")))
end

local function check_batch()
  check(query() == "200", "batched query")
  local text = machine:succeed("cat /root/query-response")
  local response = json.decode(text)
  local results = response.results
  local latest = results.latest.series.series
  check(#latest == 1 and latest[1].labels.proto == "udp", "one udp series", text)
  check(#latest[1].values == 1 and latest[1].values[1] == 250, "latest value", text)
  check(latest[1].ts[1] == "2026-10-19T08:26:30Z", "latest ts", text)
  check(#results.health.table.rows == 2, "two health rows", text)
  check(results.health.cursor, "health cursor", text)
  check(#results.names.table.rows > 0, "discovered names", text)
  check(results.future.error.reason == "unsupported", "unsupported operator", text)
  check(tonumber(response.budget.recordsRead) == 25, "records read", text)
end

---Restarts masu with its clock at value.
---@param value string
local function clock(value)
  machine:succeed("echo MASU_TEST_NOW=" .. value .. " > /run/masu-test.env")
  machine:succeed("systemctl restart masu.service")
  common.wait_port(machine, 9472)
end

local query_args = "--node node-a --service annai --metric annai_queries_total "
  .. "--from 2026-10-19T08:14:00Z --to 2026-10-19T08:28:00Z"

---`masu query` through a login shell: its status, stdout and stderr.
---@param extra? string
---@param prefix? string
---@return integer, string, string
local function cli(extra, prefix)
  local command = (prefix or "") .. "masu query " .. query_args .. " " .. (extra or "")
  local status = machine:execute("bash -lc " .. quote(command) .. " >/root/client-stdout 2>/root/client-stderr")
  return status, machine:succeed("cat /root/client-stdout"), machine:succeed("cat /root/client-stderr")
end

dandori.start_all()
machine:wait_for_unit("multi-user.target")
client:wait_for_unit("multi-user.target")

dandori.log("client-only installation creates no datastore, archive or identity")
client:succeed("command -v masu; command -v masu-query; command -v masu-store")
client:fail("getent passwd masu")
client:fail("test -e /var/lib/masu")
client:fail("systemctl cat masu.service")
client:fail("systemctl cat masu-query.service")

clock("2026-10-19T23:50:00.000000000Z")
common.push(machine, "scenario " .. data.fixtures .. "/delivery/in-order.json")
machine:succeed("printf '%s' '" .. data.tokens.reader .. "' > /run/masu-reader; chmod 600 /run/masu-reader")
machine:succeed("systemctl start masu-query.service")
machine:wait_for_unit("masu-query.service")
common.wait_port(machine, 9474)

dandori.log("batched query over the committed open day shares one scan")
check_batch()

dandori.log("reader auth and exact endpoint/content types")
check(query({ token = false }) == "401", "no token")
check(query({ token = "unknown" }) == "401", "unknown token")
check(query({ token = data.tokens.nodeA }) == "403", "a node's token")
check(query({ path = "/v1/status" }) == "404", "another path")
check(query({ method = "GET" }) == "405", "GET")
check(query({ content = "text/plain" }) == "415", "text/plain")
machine:succeed("head -c 65537 /dev/zero > /root/query-too-large")
-- Request the header decision before transmitting the intentionally oversized body.
check(query({ body = "/root/query-too-large", expect = true }) == "413", "too large")
machine:succeed("printf '{' > /root/query-bad")
check(query({ body = "/root/query-bad" }) == "400", "bad JSON")
machine:fail("curl -sS --max-time 5 https://localhost:9474/v1/query")
machine:fail("curl -sS --max-time 5 --cacert " .. data.certs .. "/ca.pem https://127.0.0.2:9474/v1/query")

dandori.log("a slow authenticated request body cannot outlive the wall deadline")
-- Headers and one byte of a two-byte body, the connection held open past the deadline: the
-- reply and the time until masu-query closed the connection (openssl's exit), in ms.
local out = machine:succeed(string.format(
  [[start=$(date +%%s%%N)
{ printf 'POST /v1/query HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer %s\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{'; sleep 16; } |
  { timeout 15 openssl s_client -quiet -verify_return_error -CAfile %s/ca.pem -servername localhost -connect 127.0.0.1:9474 2>/dev/null
    echo; echo "elapsed $(( ($(date +%%s%%N) - start) / 1000000 ))"; }]],
  data.tokens.reader, data.certs))
local elapsed = tonumber(out:match("elapsed (%d+)"))
check(elapsed and elapsed >= 8000 and elapsed < 14000, "query-timeout between 8 and 14 s", out)
check(out:match("^HTTP/1%.1 503"), "503", out)
check(out:find("query-timeout", 1, true), "query-timeout", out)
check_batch()

dandori.log("seal changes representation while retaining query results")
clock("2026-10-20T00:11:00.000000000Z")
machine:wait_until_succeeds("test -f /var/lib/masu/archive/node-a/2026-10-19.manifest.json")
check_batch()

dandori.log("the installed remote CLI retains the direct renderer and supports reductions and rates")
local direct = machine:succeed("masu-store read --root /var/lib/masu --node node-a --service annai "
  .. "--metric annai_queries_total --from 2026-10-19T08:14:00.000000000Z --to 2026-10-19T08:28:00.000000000Z")
local code, output, err = cli()
check(code == 0 and output == direct and select(2, output:gsub("\n", "")) == 25, "direct renderer", output .. err)
local last = direct:match("([^\n]+)\n$")
code, output, err = cli("--reduce last --label proto=udp")
check(code == 0 and output == last .. "\n", "reduce last", output .. err)
code, output, err = cli("--reduce last --json")
check(code == 0, "reduce last --json", err)
check(json.decode(output).results.query.series.series[1].values[1] == 250, "JSON value", output)
code, output, err = cli("--rate --step 1m")
check(code == 0 and output ~= "" and output:find("NaN", 1, true), "rate", output .. err)

dandori.log("HTTP 200 query failures preserve the documented text and JSON exit paths")
code, output, err = cli("--step 1ns")
check(code == 3 and output == "" and err:find("result-limit", 1, true), "result-limit text", output .. err)
code, output, err = cli("--step 1ns --json")
check(code == 3 and err:find("result-limit", 1, true), "result-limit JSON exit", output .. err)
check(json.decode(output).results.query.error.reason == "result-limit", "result-limit JSON", output)

dandori.log("invalid origin and hostname verification fail before any stdout")
for _, url in ipairs({ "https://localhost:9474/path", "https://127.0.0.2:9474" }) do
  code, output, err = cli("", "env MASU_QUERY_URL=" .. quote(url) .. " ")
  check(code == 2 and output == "" and err ~= "", url, output .. err)
end

dandori.log("query unit cannot mutate even an owned archive and never changes its bytes")
machine:succeed("systemctl stop masu.service")
local before = machine:succeed("find /var/lib/masu -type f -exec sha256sum {} + | sort")
check_batch()
machine:fail("nsenter -t $(systemctl show -p MainPID --value masu-query.service) -m -- touch /var/lib/masu/query-mutation")
local after = machine:succeed("find /var/lib/masu -type f -exec sha256sum {} + | sort")
check(before == after, "archive unchanged", after)

dandori.log("query listener does not take the writer lock")
machine:succeed("systemctl start masu.service")
common.wait_port(machine, 9472)
check_batch()
