// dandori-driver runs a system test (ADR 0007): it boots the test's machines, systemd-nspawn
// containers or QEMU VMs, and runs its Lua script against them, inside the test's derivation.
package main

import (
	"encoding/json"
	"fmt"
	"maps"
	"os"
	"slices"
)

// config is what the system_test builder writes: the script, the backend and, per machine,
// the start script of its NixOS system: run-<name>-nspawn or run-<name>-vm. vm machines are
// wired by VLANs, one vde_switch each.
type config struct {
	Script   string            `json:"script"`
	Backend  string            `json:"backend"`
	Machines map[string]string `json:"machines"`
	VLANs    []int             `json:"vlans"`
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
	dir, err := os.MkdirTemp("", "machines")
	if err != nil {
		return err
	}
	machines := map[string]Machine{}
	switch c.Backend {
	case "nspawn":
		if err := nspawnHost(); err != nil {
			return err
		}
		for _, name := range slices.Sorted(maps.Keys(c.Machines)) {
			machines[name] = &nspawn{name: name, run: c.Machines[name], dir: dir}
		}
	case "vm":
		if err := vlans(dir, c.VLANs); err != nil {
			return err
		}
		for _, name := range slices.Sorted(maps.Keys(c.Machines)) {
			machines[name] = &vm{name: name, run: c.Machines[name], dir: dir}
		}
	default:
		return fmt.Errorf("%s: backend %q, want nspawn or vm", path, c.Backend)
	}
	defer func() {
		for _, m := range machines {
			m.Stop()
		}
	}()
	return run(c.Script, machines, os.Stdout)
}
