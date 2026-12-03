package main

import (
	"context"
	"embed"
	"fmt"
	"io"
	"io/fs"
	"maps"
	"path/filepath"
	"slices"
	"strings"
	"time"

	lua "github.com/yuin/gopher-lua"
)

// libs holds the Lua modules scripts require: `dandori` (lua/dandori.lua), everything a test
// calls that can be written in Lua over the Go primitives of `dandori.core`, and its helpers
// (lua/dandori/*.lua). lua/dandori/core.lua only describes the primitives for LuaLS.
//
//go:embed lua
var libs embed.FS

// run executes a test script against machines; a failed assertion or a Lua error makes it
// return an error, with the script's line.
//
// The Go side, `dandori.core`, is only what Lua cannot do: the machines' primitives (start,
// stop, execute) and sleep, now, log, machines. Nothing is global: a script requires `dandori`.
func run(script string, machines map[string]Machine, log io.Writer) error {
	L := lua.NewState()
	defer L.Close()
	mt := L.NewTypeMetatable("machine")
	methods := L.SetFuncs(L.NewTable(), primitives())
	L.SetField(mt, "__index", methods)
	core := L.NewTable()
	// dandori.lua adds the composed methods to this table.
	L.SetField(core, "Machine", methods)
	L.SetField(core, "machine", L.NewFunction(func(L *lua.LState) int {
		name := L.CheckString(1)
		if machines[name] == nil {
			L.RaiseError("no machine %q (machines: %s)", name, strings.Join(slices.Sorted(maps.Keys(machines)), ", "))
		}
		ud := L.NewUserData()
		ud.Value = &handleT{name: name, m: machines[name]}
		L.SetMetatable(ud, mt)
		L.Push(ud)
		return 1
	}))
	L.SetField(core, "machines", L.NewFunction(func(L *lua.LState) int {
		names := L.NewTable()
		for _, n := range slices.Sorted(maps.Keys(machines)) {
			names.Append(lua.LString(n))
		}
		L.Push(names)
		return 1
	}))
	L.SetField(core, "log", L.NewFunction(func(L *lua.LState) int {
		fmt.Fprintln(log, L.CheckString(1))
		return 0
	}))
	L.SetField(core, "sleep", L.NewFunction(func(L *lua.LState) int {
		pause(time.Duration(float64(L.CheckNumber(1)) * float64(time.Second)))
		return 0
	}))
	L.SetField(core, "script_dir", L.NewFunction(func(L *lua.LState) int {
		L.Push(lua.LString(filepath.Dir(script)))
		return 1
	}))
	start := time.Now()
	L.SetField(core, "now", L.NewFunction(func(L *lua.LState) int {
		L.Push(lua.LNumber(time.Since(start).Seconds()))
		return 1
	}))
	L.PreloadModule("dandori.core", func(L *lua.LState) int {
		L.Push(core)
		return 1
	})
	if err := preload(L); err != nil {
		return err
	}
	// A script requires the modules next to it, such as its product's shared helpers.
	pkg := L.GetGlobal("package").(*lua.LTable)
	L.SetField(pkg, "path", lua.LString(filepath.Join(filepath.Dir(script), "?.lua")+";"+lua.LVAsString(L.GetField(pkg, "path"))))
	return L.DoFile(script)
}

// pause is sleep's implementation; tests replace it.
var pause = time.Sleep

// preload makes every embedded module requirable by its path: lua/dandori/json.lua is
// `dandori.json`. core.lua is skipped: Go provides `dandori.core`.
func preload(L *lua.LState) error {
	return fs.WalkDir(libs, "lua", func(p string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() || p == "lua/dandori/core.lua" {
			return err
		}
		src, err := libs.ReadFile(p)
		if err != nil {
			return err
		}
		name := strings.ReplaceAll(strings.TrimSuffix(strings.TrimPrefix(p, "lua/"), ".lua"), "/", ".")
		L.PreloadModule(name, func(L *lua.LState) int {
			fn, err := L.LoadString(string(src))
			if err != nil {
				L.RaiseError("%s: %v", p, err)
			}
			L.Push(fn)
			L.Call(0, 1)
			return 1
		})
		return nil
	})
}

type handleT struct {
	name string
	m    Machine
}

func check(L *lua.LState) *handleT {
	h, ok := L.CheckUserData(1).Value.(*handleT)
	if !ok {
		L.ArgError(1, "machine expected")
	}
	return h
}

func primitives() map[string]lua.LGFunction {
	return map[string]lua.LGFunction{
		"name": func(L *lua.LState) int {
			L.Push(lua.LString(check(L).name))
			return 1
		},
		"start": func(L *lua.LState) int {
			h := check(L)
			if err := h.m.Start(); err != nil {
				L.RaiseError("start %s: %v", h.name, err)
			}
			return 0
		},
		"stop": func(L *lua.LState) int {
			h := check(L)
			if err := h.m.Stop(); err != nil {
				L.RaiseError("stop %s: %v", h.name, err)
			}
			return 0
		},
		// execute(cmd) returns the command's exit status and output.
		// execute(cmd [, {timeout = seconds}]): a command past its timeout is killed, an error.
		"execute": func(L *lua.LState) int {
			h, cmd := check(L), L.CheckString(2)
			ctx := context.Background()
			if opts := L.OptTable(3, nil); opts != nil {
				if t, ok := opts.RawGetString("timeout").(lua.LNumber); ok {
					var cancel context.CancelFunc
					ctx, cancel = context.WithTimeout(ctx, time.Duration(float64(t)*float64(time.Second)))
					defer cancel()
				}
			}
			status, out, err := h.m.Execute(ctx, cmd)
			if ctx.Err() != nil {
				L.RaiseError("%s: %s: timed out:\n%s", h.name, cmd, out)
			}
			if err != nil {
				L.RaiseError("%s: %s: %v", h.name, cmd, err)
			}
			L.Push(lua.LNumber(status))
			L.Push(lua.LString(out))
			return 2
		},
	}
}
