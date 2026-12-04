-- O1 tasks 15 and 16, ported from nix/test-nix-cache.nix: see machines.nix.
local dandori = require("dandori")
local common = require("common")
local json = require("dandori.json")

local check, trim, quote = dandori.check, dandori.trim, common.quote
local values = dandori.data()
local CACHE = "http://cache:8080/nix"
local UPLOAD = CACHE .. "?compression=zstd"
local METRICS = "http://127.0.0.1:9000/metrics"
local NO_SUBSTITUTE = "--option substituters '' --option builders ''"
local MAX_BYTES_LINE = "max_bytes = " .. string.format("%d", values.templateMaxBytes)

local cache, builder, host = dandori.machine("cache"), dandori.machine("builder"), dandori.machine("host")

---Plain (not pattern) replacement of every occurrence of old in s.
local function replace(s, old, new)
  local out, i = {}, 1
  while true do
    local j, k = s:find(old, i, true)
    if not j then
      break
    end
    out[#out + 1] = s:sub(i, j - 1) .. new
    i = k + 1
  end
  out[#out + 1] = s:sub(i)
  return table.concat(out)
end

local function occurrences(s, needle)
  local n, i = 0, 1
  while true do
    local j, k = s:find(needle, i, true)
    if not j then
      return n
    end
    n, i = n + 1, k + 1
  end
end

local function sorted(list)
  local copy = { unpack(list) }
  table.sort(copy)
  return table.concat(copy, "\n")
end

dandori.start_all()

dandori.log("provision VM-only signing keys and write token")
for _, name in ipairs({ "builder", "second", "upstream", "untrusted" }) do
  builder:succeed(string.format("umask 077; nix key generate-secret --key-name %s.example.org-1 > /root/%s.sec", name, name))
end
local upstream_key = trim(builder:succeed("nix key convert-secret-to-public < /root/upstream.sec"))
local public_key = trim(builder:succeed("nix key convert-secret-to-public < /root/builder.sec"))
local token = trim(builder:succeed("head -c 32 /dev/urandom | base64 -w0"))
local token_hash = trim(builder:succeed("printf %s " .. quote(token) .. " | sha256sum | cut -d' ' -f1"))
builder:succeed("umask 077; printf %s " .. quote("machine cache login builder password " .. token .. "\n")
  .. " > /root/cache.netrc")
local template = cache:succeed("cat /etc/oroshi/oroshi.toml")
for _, placeholder in ipairs({ values.templateKey, values.upstreamTemplateKey, values.templateHash, MAX_BYTES_LINE }) do
  check(occurrences(template, placeholder) == 1, "one placeholder " .. placeholder, template)
end

local function start_cache(trust_upstream, max_bytes)
  local config = replace(replace(template, values.templateKey, public_key), values.templateHash, token_hash)
  if trust_upstream then
    config = replace(config, values.upstreamTemplateKey, upstream_key)
  end
  config = replace(config, MAX_BYTES_LINE, string.format("max_bytes = %d", max_bytes or values.templateMaxBytes))
  cache:succeed("printf %s " .. quote(config) .. " > /run/oroshi-test.toml")
  cache:succeed("systemctl restart oroshi.service")
  cache:wait_for_unit("oroshi.service")
  common.wait_for_port(cache, 8081)
  common.wait_for_port(cache, 8080)
end

start_cache(false)
local host_config = replace(host:succeed("cat /etc/nix/nix.conf"), values.templateKey, public_key)
host:succeed("printf %s " .. quote(host_config) .. " > /run/nix-test.conf")
host:succeed("cp --remove-destination /run/nix-test.conf /etc/nix/nix.conf")
host:succeed("systemctl restart nix-daemon.service")
builder:succeed("systemctl restart nix-daemon.service")

dandori.log("the unit is hardened")
-- Exposure is scored 0-100 (shown as 0.0-10.0); 30 leaves margin over the hardened unit.
cache:succeed("systemd-analyze security --threshold=30 --no-pager oroshi.service")

local function narinfo(path)
  return host:succeed("curl -fsS " .. CACHE .. "/" .. common.store_hash(path) .. ".narinfo")
end

---The Sig lines of a narinfo, as a set.
local function signatures(info)
  local set = {}
  for _, line in ipairs(common.lines(info)) do
    if line:sub(1, 5) == "Sig: " then
      set[line] = true
    end
  end
  return set
end

local function count(set)
  local n = 0
  for _ in pairs(set) do
    n = n + 1
  end
  return n
end

---The lines of a narinfo but its signatures.
local function unsigned(info)
  local out = {}
  for _, line in ipairs(common.lines(info)) do
    if line:sub(1, 5) ~= "Sig: " then
      out[#out + 1] = line
    end
  end
  return table.concat(out, "\n")
end

---The key names of a narinfo's signatures, sorted.
local function signers(info)
  local out = {}
  for line in pairs(signatures(info)) do
    out[#out + 1] = trim(line:match("^Sig: ([^:]+):"))
  end
  table.sort(out)
  return table.concat(out, ",")
end

dandori.log("local builds sign and the post-build-hook uploads in dependency order")
local nonce = trim(builder:succeed("cat /proc/sys/kernel/random/uuid"))
local instantiate = "nix-instantiate /etc/oroshi-closure.nix --argstr nonce " .. nonce
local drv_a = trim(builder:succeed(instantiate .. " -A a 2>/dev/null"))
local drv_b = trim(builder:succeed(instantiate .. " -A b 2>/dev/null"))
local a = trim(builder:succeed("nix-store -q --outputs " .. drv_a))
local b = trim(builder:succeed("nix-store -q --outputs " .. drv_b))
for _, path in ipairs({ a, b }) do
  builder:fail("nix-store --check-validity " .. path)
  host:fail("nix-store --check-validity " .. path)
end
builder:succeed("nix-store --realise " .. drv_a .. " " .. NO_SUBSTITUTE)
check(builder:succeed("nix-store --read-log " .. drv_a):find("built-a-in-vm", 1, true), "a built in the VM")
check(builder:succeed("nix-store --read-log " .. drv_b):find("built-b-in-vm", 1, true), "b built in the VM")
local uploaded = builder:succeed("cat /root/uploaded-paths")
check(uploaded == b .. "\n" .. a .. "\n", "uploaded b then a", uploaded)
check(sorted(common.lines(builder:succeed("nix-store -qR " .. a))) == sorted({ a, b }), "a's closure")
local initial = { [a] = narinfo(a), [b] = narinfo(b) }
for path, info in pairs(initial) do
  check(info:find("StorePath: " .. path .. "\n", 1, true), "StorePath", info)
  check(info:find("Compression: zstd\n", 1, true), "zstd", info)
  check(signers(info) == "builder.example.org-1", "signed by the builder only", info)
  local out = host:succeed("nix path-info --store " .. CACHE .. " --sigs " .. path)
  check(out:find("builder.example.org-1:", 1, true), "path-info shows the signature", out)
end
check(initial[a]:find("References: " .. b:gsub("^/nix/store/", "") .. "\n", 1, true), "a references b", initial[a])

dandori.log("host substitutes both paths anonymously without any build")
host:succeed("test ! -e /root/.netrc && test ! -e /etc/nix/netrc")
for _, drv in ipairs({ drv_a, drv_b }) do
  host:succeed("test ! -e " .. drv)
end
local out = host:succeed(string.format(
  "nix-store --realise %s --option substituters %s --option builders '' --option max-jobs 0 --option fallback false 2>&1",
  a, CACHE))
for _, path in ipairs({ a, b }) do
  check(out:find("copying path '" .. path .. "' from '" .. CACHE .. "'", 1, true), "substituted " .. path, out)
end
check(sorted(common.lines(host:succeed("nix-store -qR " .. a))) == sorted({ a, b }), "host has a's closure")
check(host:succeed("cat " .. b) == "dependency\n", "b's content")
check(host:succeed("cat " .. a) == "dependency\n" .. b .. "\n", "a's content")

dandori.log("repeat copy is idempotent")
local BLOBS = "find /var/lib/oroshi/blobs -type f -exec sha256sum {} + | sort"
local blobs_before = cache:succeed(BLOBS)
check(#common.lines(blobs_before) == 2, "two blobs", blobs_before)
out = builder:succeed("nix copy --to '" .. UPLOAD .. "' " .. a .. " 2>&1")
check(out:find("copying 0 paths", 1, true), "nothing to copy", out)
check(narinfo(a) == initial[a] and narinfo(b) == initial[b], "narinfos unchanged")
check(cache:succeed(BLOBS) == blobs_before, "blobs unchanged")

dandori.log("remote signing merges only trusted signatures and preserves metadata")
-- second.example.org-1 is not trusted: the upload succeeds but its signature is not stored (ADR 0017).
builder:succeed("nix store sign --store " .. CACHE .. " --key-file /root/second.sec " .. a)
check(narinfo(a) == initial[a], "an untrusted signature is not stored", narinfo(a))
-- Trust the upstream key for this step only; the mixed-closure step needs it untrusted first.
start_cache(true)
builder:succeed("nix store sign --store " .. CACHE .. " --key-file /root/upstream.sec " .. a)
local merged = narinfo(a)
check(signers(merged) == "builder.example.org-1,upstream.example.org-1", "both signatures", merged)
for line in pairs(signatures(initial[a])) do
  check(signatures(merged)[line], "the builder's signature kept", merged)
end
check(unsigned(merged) == unsigned(initial[a]), "metadata preserved", merged)
check(narinfo(b) == initial[b], "b unchanged")
check(cache:succeed(BLOBS) == blobs_before, "blobs unchanged")
out = host:succeed("nix path-info --store " .. CACHE .. " --option narinfo-cache-positive-ttl 0 --sigs " .. a)
check(out:find("builder.example.org-1:", 1, true) and out:find("upstream.example.org-1:", 1, true), "both in path-info", out)
start_cache(false)

local JOURNAL_UNIT = "oroshi.service"
local NETRC = "--netrc-file /root/cache.netrc"
-- Every file a refused upload could leave behind: blobs and partial temp files.
local STATE_FILES = "find /var/lib/oroshi/blobs /var/lib/oroshi/tmp -type f -exec sha256sum {} + | sort"

local function events()
  return common.events(cache, JOURNAL_UNIT)
end

local function matches(e, event, fields)
  if e.event ~= event then
    return false
  end
  for k, v in pairs(fields) do
    if e[k] ~= v then
      return false
    end
  end
  return true
end

---The names of events, for failure messages.
local function describe(list)
  local names = {}
  for _, e in ipairs(list or {}) do
    names[#names + 1] = tostring(e.event) .. (e.reason and ("(" .. e.reason .. ")") or "")
  end
  return table.concat(names, ", ")
end

---Waits for event (with fields) among the events after the first seen; returns those.
local function wait_event(seen, event, fields)
  local new
  for _ = 1, 20 do
    local all = events()
    new = { unpack(all, seen + 1) }
    for _, e in ipairs(new) do
      if matches(e, event, fields) then
        return new
      end
    end
    dandori.sleep(0.5)
  end
  error(string.format("no %s event in %s", event, describe(new)))
end

local function status(target)
  return common.code(builder, CACHE .. "/" .. target)
end

-- Expect lets early refusals answer before the body is sent.
local function put(target, body, auth)
  return common.code(builder, string.format("-H 'Expect: 100-continue' %s -T %s %s/%s", auth or NETRC, body, CACHE, target))
end

---A PUT refused with code and one refusal event, storage unchanged.
local function refused(code, target, body, event, auth, fields)
  fields.module = "nix"
  local seen = #events()
  local files = cache:succeed(STATE_FILES)
  check(put(target, body, auth) == tostring(code), target .. " refused with " .. code)
  local new = wait_event(seen, event, fields)
  local refusals = 0
  for _, e in ipairs(new) do
    if e.event == "upload-refused" or e.event == "auth-refused" then
      refusals = refusals + 1
    end
  end
  check(refusals == 1, "one refusal event", describe(new))
  check(cache:succeed(STATE_FILES) == files, target .. " left nothing")
end

local function metric(series)
  return common.metric(cache, METRICS, series)
end

dandori.log("a closure mixing an upstream-signed and a built path needs both keys")
builder:succeed("echo upstream-" .. nonce .. " > /root/upstream-content")
local u = trim(builder:succeed(string.format(
  "nix store add-file --store file:///root/upstream --name oroshi-upstream-%s /root/upstream-content 2>/dev/null", nonce)))
builder:succeed("nix store sign --store file:///root/upstream --key-file /root/upstream.sec " .. u)
builder:succeed("nix copy --from file:///root/upstream " .. u)
local local_sigs = builder:succeed("nix path-info --sigs " .. u)
check(local_sigs:find("upstream.example.org-1:", 1, true) and not local_sigs:find("builder.example.org-1:", 1, true),
  "u signed upstream only", local_sigs)
local seen = #events()
builder:fail("nix copy --to '" .. UPLOAD .. "' " .. u)
wait_event(seen, "upload-refused", { module = "nix", kind = "narinfo", reason = "untrusted-key" })
check(status(common.store_hash(u) .. ".narinfo") == "404", "u refused")
start_cache(true)
local drv_m = trim(builder:succeed("nix-instantiate /etc/oroshi-mixed.nix --argstr upstream " .. u .. " 2>/dev/null"))
local m = trim(builder:succeed("nix-store -q --outputs " .. drv_m))
builder:succeed("nix-store --realise " .. drv_m .. " " .. NO_SUBSTITUTE)
check(trim(builder:succeed("tail -n 1 /root/uploaded-paths")) == m, "m uploaded last")
check(sorted(common.lines(builder:succeed("nix-store -qR " .. m))) == sorted({ m, u }), "m's closure")
local info_u, info_m = narinfo(u), narinfo(m)
-- oroshi adds no signature: each path keeps only its producer's.
check(signers(info_u) == "upstream.example.org-1", "u keeps the upstream signature", info_u)
check(signers(info_m) == "builder.example.org-1", "m keeps the builder signature", info_m)
check(info_m:find("References: " .. u:gsub("^/nix/store/", "") .. "\n", 1, true), "m references u", info_m)

dandori.log("prepare an added closure and its narinfo variants")
local paths = json.decode(builder:succeed(
  "nix-instantiate --eval --strict --json --read-write-mode /etc/oroshi-refusal.nix --argstr nonce " .. nonce .. " 2>/dev/null"))
local d, r = paths.d, paths.r
check(builder:succeed("nix-store -q --references " .. r):find(d:gsub("^/nix/store/", ""), 1, true), "r references d")
builder:succeed(string.format("nix copy --to file:///root/fresh %s %s", d, r))
for _, key in ipairs({ "untrusted", "builder" }) do
  builder:succeed(string.format("nix store sign --store file:///root/fresh --key-file /root/%s.sec %s %s", key, d, r))
end
local variants = {}
for name, path in pairs({ d = d, r = r }) do
  local info = builder:succeed("cat /root/fresh/" .. common.store_hash(path) .. ".narinfo")
  local base, sig, ca, head, nar = {}, {}, {}, {}, nil
  for _, line in ipairs(common.lines(info)) do
    if line:sub(1, 5) == "Sig: " then
      sig[trim(line:match("^Sig: ([^:]+):"))] = line
    else
      base[#base + 1] = line
      nar = nar or line:match("^URL: (.+)$")
      if line:sub(1, 4) == "CA: " then
        ca[#ca + 1] = line
      else
        head[#head + 1] = line
      end
    end
  end
  -- Nix and oroshi serialize Sig before CA; keep that order so served text is comparable.
  local function with(signature)
    local out = { unpack(head) }
    out[#out + 1] = signature
    for _, line in ipairs(ca) do
      out[#out + 1] = line
    end
    return out
  end
  variants[name] = {
    nar = nar,
    unsigned = base,
    untrusted = with(sig["untrusted.example.org-1"]),
    trusted = with(sig["builder.example.org-1"]),
  }
  for _, kind in ipairs({ "unsigned", "untrusted", "trusted" }) do
    local text = table.concat(variants[name][kind], "\n") .. "\n"
    builder:succeed("printf %s " .. quote(text) .. string.format(" > /root/%s-%s.narinfo", name, kind))
  end
end
local nar_d, nar_r = variants.d.nar, variants.r.nar
-- The conflicting variant changes only NarHash.
local nar_hash_r
for _, line in ipairs(variants.r.unsigned) do
  nar_hash_r = nar_hash_r or (line:sub(1, 9) == "NarHash: " and line or nil)
end
local conflict = {}
for _, line in ipairs(variants.d.trusted) do
  conflict[#conflict + 1] = line:sub(1, 9) == "NarHash: " and nar_hash_r or line
end
check(table.concat(conflict, "\n") ~= table.concat(variants.d.trusted, "\n"), "the conflict differs")
builder:succeed("printf %s " .. quote(table.concat(conflict, "\n") .. "\n") .. " > /root/d-conflict.narinfo")
for _, path in ipairs({ d, r }) do
  check(status(common.store_hash(path) .. ".narinfo") == "404", "not yet uploaded: " .. path)
end

dandori.log("writes without a nix:write token are refused before any storage")
out = builder:succeed(string.format(
  "curl -sS -D - -o /dev/null -H 'Expect: 100-continue' -T /root/fresh/%s %s/%s", nar_d, CACHE, nar_d))
check(out:find("HTTP/1.1 401 ", 1, true), "401", out)
check(out:lower():find('www%-authenticate: basic realm="oroshi"'), "Basic realm", out)
refused(401, nar_d, "/root/fresh/" .. nar_d, "auth-refused", "", { token = "unknown" })
refused(401, nar_d, "/root/fresh/" .. nar_d, "auth-refused", "-H 'Authorization: Bearer not-a-token'", { token = "unknown" })
refused(403, nar_d, "/root/fresh/" .. nar_d, "auth-refused", "-H 'Authorization: Bearer " .. values.readerToken .. "'",
  { token = "reader" })
check(status(nar_d) == "404", "no NAR stored")

dandori.log("NAR hash mismatch and oversize NARs leave no blob")
refused(400, nar_r, "/root/fresh/" .. nar_d, "upload-refused", nil, { kind = "nar", reason = "hash-mismatch" })
builder:succeed(string.format("head -c %d /dev/urandom > /root/oversize", values.maxNarBytes + 1))
local oversize = trim(builder:succeed("nix-hash --type sha256 --flat --base32 /root/oversize"))
refused(413, "nar/" .. oversize .. ".nar", "/root/oversize", "upload-refused", nil, { kind = "nar", reason = "too-large" })
check(status(nar_r) == "404" and status("nar/" .. oversize .. ".nar") == "404", "no blob left")

dandori.log("narinfos are refused without their NAR, trusted signature or references")
local function refused_narinfo(code, path, variant, reason)
  refused(code, common.store_hash(path) .. ".narinfo", "/root/" .. variant .. ".narinfo", "upload-refused", nil,
    { kind = "narinfo", reason = reason })
end
refused_narinfo(400, d, "d-trusted", "missing-nar")
check(status(common.store_hash(d) .. ".narinfo") == "404", "d refused")
for _, name in ipairs({ "d", "r" }) do
  local nar = variants[name].nar
  check(put(nar, "/root/fresh/" .. nar) == "204", "NAR " .. name .. " stored")
end
for variant, reason in pairs({ ["d-unsigned"] = "unsigned", ["d-untrusted"] = "untrusted-key" }) do
  refused_narinfo(400, d, variant, reason)
  check(status(common.store_hash(d) .. ".narinfo") == "404", variant .. " refused")
end
refused_narinfo(400, r, "r-trusted", "missing-reference")
check(status(common.store_hash(r) .. ".narinfo") == "404", "r refused")

dandori.log("the same narinfos commit once valid, and a conflicting one is 409")
for _, case in ipairs({ { "d", d }, { "r", r } }) do
  local name, path = case[1], case[2]
  check(put(common.store_hash(path) .. ".narinfo", "/root/" .. name .. "-trusted.narinfo") == "200", name .. " committed")
  check(narinfo(path) == table.concat(variants[name].trusted, "\n") .. "\n", name .. " served as uploaded")
end
local committed_d = narinfo(d)
refused_narinfo(409, d, "d-conflict", "conflict")
check(narinfo(d) == committed_d, "d unchanged")

dandori.log("nix-cache-info PUT is ignored and other PUTs are forbidden")
local cache_info = builder:succeed("curl -fsS " .. CACHE .. "/nix-cache-info")
builder:succeed("printf 'StoreDir: /nix/store\\n' > /root/nix-cache-info")
check(put("nix-cache-info", "/root/nix-cache-info") == "204", "nix-cache-info PUT ignored")
check(builder:succeed("curl -fsS " .. CACHE .. "/nix-cache-info") == cache_info, "nix-cache-info unchanged")
refused(403, "log/oroshi", "/root/nix-cache-info", "upload-refused", nil, { kind = "other", reason = "bad-name" })

dandori.log("upload and refusal metrics moved and validate")
cache:succeed("masu validate --metrics " .. METRICS)
check(metric('oroshi_uploads_total{module="nix",result="committed"}') > 0, "committed uploads")
check(metric('oroshi_uploads_total{module="nix",result="refused"}') >= 8, "refused uploads")
check(metric('oroshi_auth_refusals_total{module="nix"}') >= 3, "auth refusals")

dandori.log("a restarted cache still serves and substitutes every path, and enforces its cap")
local served = { a, b, u, m, d, r }
local before = {}
for _, path in ipairs(served) do
  before[path] = narinfo(path)
end
local files = cache:succeed(STATE_FILES)
local stored = metric("oroshi_stored_bytes")
local pid = trim(cache:succeed("systemctl show -P MainPID oroshi.service"))
start_cache(true, stored)
check(trim(cache:succeed("systemctl show -P MainPID oroshi.service")) ~= pid, "restarted")
for _, path in ipairs(served) do
  check(narinfo(path) == before[path], "served unchanged: " .. path)
  local nar = before[path]:match("\nURL: ([^\n]+)") or before[path]:match("^URL: ([^\n]+)")
  check(status(nar) == "200", "NAR served: " .. nar)
end
check(cache:succeed(STATE_FILES) == files, "storage unchanged")
host:succeed(string.format("nix-store --delete --ignore-liveness %s %s", a, b))
out = host:succeed(string.format(
  "nix-store --realise %s %s --option substituters %s --option narinfo-cache-positive-ttl 0 "
  .. "--option builders '' --option max-jobs 0 --option fallback false 2>&1", a, r, CACHE))
for _, path in ipairs({ a, b, r, d }) do
  check(out:find("copying path '" .. path .. "' from '" .. CACHE .. "'", 1, true), "substituted " .. path, out)
end
check(host:succeed("cat " .. a) == "dependency\n" .. b .. "\n", "a's content")
check(host:succeed("cat " .. r) == d .. "\n", "r's content")
builder:succeed("head -c 512 /dev/urandom > /root/over-cap")
local over_cap = trim(builder:succeed("nix-hash --type sha256 --flat --base32 /root/over-cap"))
refused(507, "nar/" .. over_cap .. ".nar", "/root/over-cap", "upload-refused", nil, { kind = "nar", reason = "storage-full" })

dandori.log("every cache log line and the metrics endpoint still validate")
local names = common.event_names(cache, JOURNAL_UNIT)
for _, e in ipairs({ "upload-committed", "upload-refused", "auth-refused" }) do
  check(names[e], "event " .. e)
end
common.validate(cache, { JOURNAL_UNIT }, METRICS)
