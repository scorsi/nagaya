package main

import (
	"bufio"
	"context"
	"encoding/base64"
	"fmt"
	"io"
	"math"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
)

// vm is a machine booted as a QEMU VM by nixpkgs' run-<name>-vm script (the qemu-vm module of
// nixpkgs' test framework). Its backdoor service gives a root shell on hvc0, which QEMU connects
// to a socket the driver listens on; commands go through it as nixpkgs' Python driver sends
// them: output in base64 on one line, then the exit status.
type vm struct {
	name, run, dir string
	// launch makes the process of the start script; tests replace it.
	launch func(run string, args []string) *exec.Cmd

	mu    sync.Mutex // one command at a time on the shell
	proc  *exec.Cmd
	shell net.Conn
	out   *bufio.Reader
}

// switchInputs keeps the vde_switches' stdin open: one reads commands from it and exits on EOF,
// which an unreferenced pipe would reach as soon as the garbage collector closes it.
var switchInputs []io.WriteCloser

// vlans starts one vde_switch hub per VLAN, as nixpkgs' driver does, and exports
// QEMU_VDE_SOCKET_<n> for the start scripts. The switches end with the driver.
func vlans(dir string, numbers []int) error {
	for _, n := range numbers {
		sock := filepath.Join(dir, fmt.Sprintf("vde%d.ctl", n))
		cmd := exec.Command("vde_switch", "--sock", sock, "--dirmode", "0700", "--hub")
		in, err := cmd.StdinPipe()
		if err != nil {
			return err
		}
		switchInputs = append(switchInputs, in)
		if err := cmd.Start(); err != nil {
			return fmt.Errorf("vlan %d: %w", n, err)
		}
		deadline := time.Now().Add(10 * time.Second)
		for {
			if _, err := os.Stat(filepath.Join(sock, "ctl")); err == nil {
				break
			}
			if time.Now().After(deadline) {
				return fmt.Errorf("vlan %d: vde_switch made no control socket", n)
			}
			time.Sleep(50 * time.Millisecond)
		}
		os.Setenv(fmt.Sprintf("QEMU_VDE_SOCKET_%d", n), sock)
	}
	return nil
}

func (m *vm) Start() error {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.proc != nil {
		return nil
	}
	state := filepath.Join(m.dir, m.name)
	if err := os.MkdirAll(filepath.Join(state, "shared"), 0o755); err != nil {
		return err
	}
	shellPath := filepath.Join(state, "shell.sock")
	os.Remove(shellPath)
	listener, err := net.Listen("unix", shellPath)
	if err != nil {
		return err
	}
	defer listener.Close()
	args := []string{
		"-chardev", "socket,id=shell,path=" + shellPath,
		"-device", "virtio-serial",
		"-device", "virtconsole,chardev=shell",
		"-device", "virtio-rng-pci",
		"-serial", "stdio",
		// The monitor would take stdio too with -nographic; the driver does not use it.
		"-monitor", "none",
		"-no-reboot",
		"-nographic",
	}
	launch := m.launch
	if launch == nil {
		launch = func(run string, args []string) *exec.Cmd { return exec.Command(run, args...) }
	}
	m.proc = launch(m.run, args)
	env := m.proc.Env
	if env == nil {
		env = os.Environ()
	}
	m.proc.Env = append(env, "TMPDIR="+state, "SHARED_DIR="+filepath.Join(state, "shared"), "USE_TMPDIR=1")
	m.proc.Stdout, m.proc.Stderr = console, console // the machine's console, in the build log
	if err := m.proc.Start(); err != nil {
		return err
	}
	exited := make(chan error, 1)
	go func() { exited <- m.proc.Wait() }()
	accepted := make(chan net.Conn, 1)
	go func() {
		if c, err := listener.Accept(); err == nil {
			accepted <- c
		}
	}()
	select {
	case m.shell = <-accepted:
	case err := <-exited:
		return fmt.Errorf("machine %s: QEMU exited before connecting its shell: %v", m.name, err)
	}
	// The backdoor announces itself once the guest booted far enough; nothing may follow.
	m.out = bufio.NewReader(m.shell)
	var seen strings.Builder
	for !strings.Contains(seen.String(), "Spawning backdoor root shell...") {
		chunk := make([]byte, 1024)
		n, err := m.out.Read(chunk)
		if err != nil {
			return fmt.Errorf("machine %s: shell closed while booting: %v", m.name, err)
		}
		seen.Write(chunk[:n])
	}
	return nil
}

func (m *vm) Execute(ctx context.Context, command string) (int, string, error) {
	if err := m.Start(); err != nil {
		return 0, "", err
	}
	m.mu.Lock()
	defer m.mu.Unlock()
	prefix := ""
	if deadline, ok := ctx.Deadline(); ok {
		prefix = fmt.Sprintf("timeout %d ", int(math.Ceil(time.Until(deadline).Seconds())))
	}
	// /etc/profile gives the guest's PATH, as in a container.
	script := "set -eo pipefail; export USER=root HOME=/root; if [ -e /etc/profile ]; then source /etc/profile; fi; set -u; " + command
	// stdout only, as nixpkgs' driver and the nspawn backend: stderr goes to the console.
	line := fmt.Sprintf("%sbash -c %s | (base64 -w 0; echo)\n", prefix, shellQuote(script))
	if _, err := m.shell.Write([]byte(line)); err != nil {
		return 0, "", err
	}
	encoded, err := m.out.ReadString('\n')
	if err != nil {
		return 0, "", fmt.Errorf("shell: %w", err)
	}
	out, err := base64.StdEncoding.DecodeString(strings.TrimSpace(encoded))
	if err != nil {
		return 0, "", fmt.Errorf("shell output: %w", err)
	}
	if _, err := m.shell.Write([]byte("echo ${PIPESTATUS[0]}\n")); err != nil {
		return 0, "", err
	}
	rc, err := m.out.ReadString('\n')
	if err != nil {
		return 0, "", fmt.Errorf("shell: %w", err)
	}
	status, err := strconv.Atoi(strings.TrimSpace(rc))
	if err != nil {
		return 0, "", fmt.Errorf("shell status %q: %w", rc, err)
	}
	return status, string(out), nil
}

func (m *vm) Stop() error {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.proc == nil || m.proc.Process == nil {
		return nil
	}
	if m.shell != nil {
		m.shell.Close()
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

// shellQuote quotes s for bash, as nixpkgs' driver does with shlex.quote.
func shellQuote(s string) string {
	return "'" + strings.ReplaceAll(s, "'", `'\''`) + "'"
}
