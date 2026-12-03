package main

import "context"

// Machine is a test machine: a NixOS system the script drives (ADR 0007), booted by a backend:
// nspawn.go's containers or vm.go's QEMU VMs.
type Machine interface {
	// Start boots the machine and returns once it is up; starting it again does nothing.
	Start() error
	// Execute runs a shell command in the machine, as root, and returns its exit status and
	// output (stdout and stderr). A command still running at ctx's deadline is killed.
	Execute(ctx context.Context, command string) (int, string, error)
	Stop() error
}
