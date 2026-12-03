package main

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"
)

// Machine is a test machine: a NixOS system the script drives (ADR 0007).
type Machine interface {
	// Start boots the machine and returns once it is up; starting it again does nothing.
	Start() error
	// Execute runs a shell command in the machine, as root, and returns its exit status and
	// output (stdout and stderr).
	Execute(ctx context.Context, command string) (int, string, error)
	Stop() error
}

// nspawn is a machine booted by nixpkgs' run-<name>-nspawn script (the nspawn-container module):
// it brings up the machine's network, then systemd-nspawn, which reports on NOTIFY_SOCKET.
type nspawn struct {
	name, run, dir string
	proc           *exec.Cmd
	leader         int
}

// nspawnHost sets up what systemd-nspawn needs in the build sandbox, where the driver is root
// in a user namespace (the uid-range system feature), as nixpkgs' driver does.
func nspawnHost() error {
	// The sandbox may lack the mount points themselves.
	for _, d := range []string{"/run", "/sys/fs/cgroup"} {
		if err := os.MkdirAll(d, 0o755); err != nil {
			return err
		}
	}
	steps := [][]string{}
	if syscall.Access("/run", 2) != nil {
		steps = append(steps, []string{"mount", "-t", "tmpfs", "none", "/run"})
	}
	if mounts, err := os.ReadFile("/proc/mounts"); err != nil || !strings.Contains(string(mounts), " /sys/fs/cgroup cgroup2 ") {
		steps = append(steps, []string{"mount", "-t", "cgroup2", "none", "/sys/fs/cgroup"})
	}
	for _, s := range steps {
		if o, err := exec.Command(s[0], s[1:]...).CombinedOutput(); err != nil {
			return fmt.Errorf("%s: %w: %s", strings.Join(s, " "), err, o)
		}
	}
	if err := os.MkdirAll("/run/netns", 0o755); err != nil {
		return err
	}
	if _, err := os.Lstat("/var/run"); err != nil {
		if err := os.MkdirAll("/var", 0o755); err != nil {
			return err
		}
		if err := os.Symlink("/run", "/var/run"); err != nil {
			return err
		}
	}
	// systemd-nspawn wants both, which the sandbox lacks.
	if _, err := os.Stat("/etc/os-release"); err != nil {
		if err := os.WriteFile("/etc/os-release", nil, 0o644); err != nil {
			return err
		}
	}
	if b, err := os.ReadFile("/etc/machine-id"); err != nil || len(b) == 0 {
		if o, err := exec.Command("systemd-machine-id-setup").CombinedOutput(); err != nil {
			return fmt.Errorf("systemd-machine-id-setup: %w: %s", err, o)
		}
	}
	return nil
}

func (m *nspawn) Start() error {
	if m.proc != nil {
		return nil
	}
	sockPath := filepath.Join(m.dir, m.name+".sock")
	os.Remove(sockPath)
	sock, err := net.ListenUnixgram("unixgram", &net.UnixAddr{Name: sockPath, Net: "unixgram"})
	if err != nil {
		return err
	}
	defer sock.Close()
	root := filepath.Join(m.dir, m.name)
	if err := os.MkdirAll(root, 0o755); err != nil {
		return err
	}
	m.proc = exec.Command(m.run)
	m.proc.Env = append(os.Environ(), "RUN_NSPAWN_ROOT_DIR="+root, "NOTIFY_SOCKET="+sockPath)
	m.proc.Stdout, m.proc.Stderr = os.Stderr, os.Stderr // the machine's console, in the build log
	if err := m.proc.Start(); err != nil {
		return err
	}
	exited := make(chan error, 1)
	go func() { exited <- m.proc.Wait() }()
	ready := false
	buf := make([]byte, 4096)
	for !ready || m.leader == 0 {
		select {
		case err := <-exited:
			return fmt.Errorf("machine %s: systemd-nspawn exited while booting: %v", m.name, err)
		default:
		}
		sock.SetReadDeadline(time.Now().Add(time.Second))
		n, _, err := sock.ReadFromUnix(buf)
		if err != nil {
			continue
		}
		for _, line := range strings.Split(string(buf[:n]), "\n") {
			if line == "READY=1" {
				ready = true
			}
			if pid, ok := strings.CutPrefix(line, "X_NSPAWN_LEADER_PID="); ok {
				m.leader, _ = strconv.Atoi(pid)
			}
		}
	}
	return nil
}

func (m *nspawn) Execute(ctx context.Context, command string) (int, string, error) {
	if err := m.Start(); err != nil {
		return 0, "", err
	}
	// /etc/profile gives the machine's PATH, as nixpkgs' driver does.
	script := "set -eo pipefail; USER=root HOME=/root source /etc/profile; set -u; " + command
	cmd := exec.CommandContext(ctx, "nsenter", "--target", strconv.Itoa(m.leader),
		"--mount", "--uts", "--ipc", "--net", "--pid", "--cgroup", "--", "bash", "-c", script)
	var out bytes.Buffer
	cmd.Stdout, cmd.Stderr = &out, &out
	err := cmd.Run()
	var exit *exec.ExitError
	switch {
	case err == nil:
		return 0, out.String(), nil
	case errors.As(err, &exit) && ctx.Err() == nil:
		return exit.ExitCode(), out.String(), nil
	}
	return 0, out.String(), err
}

func (m *nspawn) Stop() error {
	if m.proc == nil || m.proc.Process == nil {
		return nil
	}
	m.proc.Process.Signal(syscall.SIGTERM)
	done := make(chan struct{})
	go func() { m.proc.Process.Wait(); close(done) }()
	select {
	case <-done:
	case <-time.After(30 * time.Second):
		m.proc.Process.Kill()
	}
	m.proc = nil
	return nil
}
