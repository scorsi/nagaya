package main

import (
	"context"
	"io"
	"os"
)

// Machine is a test machine: a NixOS system the script drives (ADR 0007), booted by a backend:
// nspawn.go's containers or vm.go's QEMU VMs.
type Machine interface {
	// Start boots the machine and returns once it is up; starting it again does nothing.
	Start() error
	// Execute runs a shell command in the machine, as root, and returns its exit status and
	// stdout, as nixpkgs' driver does (stderr goes to the build log; `2>&1` captures it). A command
	// still running at ctx's deadline is killed.
	Execute(ctx context.Context, command string) (int, string, error)
	Stop() error
}

// console is the build log for what machines and commands print: not an *os.File, so exec gives
// each process a blocking pipe of its own and copies it, whatever mode the log's descriptor is in
// (a QEMU run script once failed writing to it: "Resource temporarily unavailable").
var console io.Writer = struct{ io.Writer }{os.Stderr}
