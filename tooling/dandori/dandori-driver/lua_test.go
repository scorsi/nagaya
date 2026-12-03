package main

import (
	"bytes"
	"context"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// fake runs commands in a host shell; `systemctl show` answers the next of units' states.
type fake struct {
	started int
	units   []string
}

func (f *fake) Start() error { f.started++; return nil }
func (f *fake) Stop() error  { return nil }
func (f *fake) Execute(ctx context.Context, cmd string) (int, string, error) {
	if strings.HasPrefix(cmd, "systemctl show") {
		state := f.units[0]
		if len(f.units) > 1 {
			f.units = f.units[1:]
		}
		return 0, state + "\n", nil
	}
	if strings.HasPrefix(cmd, "systemctl status") {
		return 3, "kekkai-node.service: failed (Result: exit-code)\n", nil
	}
	out, err := exec.CommandContext(ctx, "sh", "-c", cmd).CombinedOutput()
	var exit *exec.ExitError
	if errors.As(err, &exit) {
		return exit.ExitCode(), string(out), nil
	}
	return 0, string(out), err
}

// script runs a Lua script against machines a and b.
func script(t *testing.T, src string, a, b *fake) (string, error) {
	t.Helper()
	pause = func(time.Duration) {}
	file := filepath.Join(t.TempDir(), "test.lua")
	if err := os.WriteFile(file, []byte(src), 0o644); err != nil {
		t.Fatal(err)
	}
	var log bytes.Buffer
	err := run(file, map[string]Machine{"a": a, "b": b}, &log)
	return log.String(), err
}

func TestScript(t *testing.T) {
	dir := t.TempDir()
	a, b := &fake{units: []string{"activating", "activating", "active"}}, &fake{units: []string{"active"}}
	log, err := script(t, `
local dandori = require("dandori")
local a, b = dandori.machine("a"), dandori.machine("b")
dandori.start_all()
dandori.log(a:succeed("echo hello"))
local n = 0
dandori.retry(function() n = n + 1; return n == 3 end, "the third call")
assert(n == 3, "retry called " .. n .. " times")
a:fail("exit 3")
local status, out = a:execute("echo oops; exit 2")
assert(status == 2 and out == "oops\n", "execute: " .. status .. " " .. out)
-- succeeds on the third try
a:wait_until_succeeds("n=$(cat `+dir+`/n 2>/dev/null || echo 0); echo $((n+1)) > `+dir+`/n; [ $n -ge 2 ]")
a:wait_until_fails("false")
a:wait_for_unit("kekkai-node")
b:wait_for_unit("kekkai-node", { timeout = 1 })
`, a, b)
	if err != nil {
		t.Fatal(err)
	}
	if log != "hello\n\n" || a.started != 1 || b.started != 1 {
		t.Fatalf("log %q, started a %d b %d", log, a.started, b.started)
	}
}

func TestRequire(t *testing.T) {
	pause = func(time.Duration) {}
	dir := t.TempDir()
	os.WriteFile(filepath.Join(dir, "common.lua"), []byte("return { greet = function(m) return m:succeed('echo hi from ' .. m:name()) end }"), 0o644)
	os.WriteFile(filepath.Join(dir, "test.lua"), []byte("local dandori = require('dandori')\ndandori.log(require('common').greet(dandori.machine('a')))"), 0o644)
	var log bytes.Buffer
	if err := run(filepath.Join(dir, "test.lua"), map[string]Machine{"a": &fake{}}, &log); err != nil || log.String() != "hi from a\n\n" {
		t.Fatalf("log %q, %v", log.String(), err)
	}
}

func TestScriptErrors(t *testing.T) {
	for _, tc := range []struct {
		name, src string
		units     []string
		want      []string
	}{
		{"succeed fails", "\ndandori.machine('a'):succeed('echo boom; exit 4')", nil, []string{"test.lua:3:", "a: echo boom; exit 4 failed (status 4):", "boom"}},
		{"fail succeeds", "dandori.machine('a'):fail('true')", nil, []string{"succeeded, expected a failure"}},
		{"timeout", "dandori.machine('a'):wait_until_succeeds('false', { timeout = 0.01 })", nil, []string{"did not succeed within 0.01s"}},
		{"unit failed", "dandori.machine('a'):wait_for_unit('kekkai-node')", []string{"activating", "failed"}, []string{"unit kekkai-node failed", "Result: exit-code"}},
		{"unit never active", "dandori.machine('a'):wait_for_unit('x', { timeout = 0.01 })", []string{"inactive"}, []string{`unit x not active within 0.01s (state "inactive")`}},
		{"unknown machine", "dandori.machine('c')", nil, []string{`no machine "c" (machines: a, b)`}},
		{"command timeout", "dandori.machine('a'):succeed('sleep 5', { timeout = 0.2 })", nil, []string{"a: sleep 5: timed out"}},
		{"retry timeout", "dandori.retry(function() return false end, 'the moon', { timeout = 0.01 })", nil, []string{"test.lua:2:", "the moon: not within 0.01s"}},
		{"check fails", "dandori.check(1 == 2, 'sums', 'got 2')", nil, []string{"test.lua:2:", "sums:\ngot 2"}},
		{"lua error", "local x = nil + 1", nil, []string{"test.lua:2:", "cannot perform add operation"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			_, err := script(t, "local dandori = require('dandori')\n"+tc.src, &fake{units: append(tc.units, "inactive")}, &fake{})
			for _, w := range tc.want {
				if err == nil || !strings.Contains(err.Error(), w) {
					t.Errorf("error %v, want it to contain %q", err, w)
				}
			}
		})
	}
}

func TestJSONAndRead(t *testing.T) {
	pause = func(time.Duration) {}
	dir := t.TempDir()
	os.WriteFile(filepath.Join(dir, "data.json"), []byte(`{"keys": {"a": "k1"}, "n": [1, 2.5, -3e2]}`), 0o644)
	os.WriteFile(filepath.Join(dir, "test.lua"), []byte(`
local dandori = require("dandori")
local json = require("dandori.json")
local d = json.decode(dandori.read("data.json"))
assert(d.keys.a == "k1" and #d.n == 3 and d.n[2] == 2.5 and d.n[3] == -300, "data.json")
local v = json.decode([[ {"s": "a\"b\\c\ndé😀", "t": true, "f": false, "z": null, "e": [], "o": {}} ]])
assert(v.s == "a\"b\\c\nd\195\169\240\159\152\128", "escapes: " .. v.s)
assert(v.t == true and v.f == false and v.z == nil and #v.e == 0 and next(v.o) == nil, "literals")
local ok, err = pcall(json.decode, '{"a": 1,}')
assert(not ok and err:find("expected a key at offset"), tostring(err))
ok, err = pcall(json.decode, '[1] x')
assert(not ok and err:find("trailing text"), tostring(err))
ok, err = pcall(dandori.read, "missing.json")
assert(not ok and err:find("read missing.json"), tostring(err))
`), 0o644)
	var log bytes.Buffer
	if err := run(filepath.Join(dir, "test.lua"), map[string]Machine{"a": &fake{}}, &log); err != nil {
		t.Fatal(err)
	}
}
