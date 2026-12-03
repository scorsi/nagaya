// dandori-driver runs a system test (ADR 0007): it boots the test's machines as systemd-nspawn
// containers and runs its Lua script against them, inside the test's derivation.
package main

import (
	"encoding/json"
	"fmt"
	"maps"
	"os"
	"slices"
)

// config is what the system_test builder writes: the script and, per machine, the
// run-<name>-nspawn command of its NixOS system.
type config struct {
	Script   string            `json:"script"`
	Machines map[string]string `json:"machines"`
}

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintln(os.Stderr, "usage: dandori-driver <config.json>")
		os.Exit(2)
	}
	if err := drive(os.Args[1]); err != nil {
		fmt.Fprintln(os.Stderr, "dandori-driver:", err)
		os.Exit(1)
	}
}

func drive(path string) error {
	b, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	var c config
	if err := json.Unmarshal(b, &c); err != nil {
		return fmt.Errorf("%s: %w", path, err)
	}
	if err := nspawnHost(); err != nil {
		return err
	}
	dir, err := os.MkdirTemp("", "machines")
	if err != nil {
		return err
	}
	machines := map[string]Machine{}
	for _, name := range slices.Sorted(maps.Keys(c.Machines)) {
		machines[name] = &nspawn{name: name, run: c.Machines[name], dir: dir}
	}
	defer func() {
		for _, m := range machines {
			m.Stop()
		}
	}()
	return run(c.Script, machines, os.Stdout)
}
