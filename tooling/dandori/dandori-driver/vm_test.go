package main

import (
	"context"
	"fmt"
	"net"
	"os"
	"os/exec"
	"strings"
	"testing"
	"time"
)

// TestHelperVM is not a test: it is the fake VM the vm tests launch, a bash on the shell socket
// that announces itself as nixpkgs' backdoor does.
func TestHelperVM(t *testing.T) {
	if os.Getenv("DANDORI_FAKE_VM") == "" {
		return
	}
	var path string
	for i, a := range os.Args {
		if a == "-chardev" {
			path = strings.TrimPrefix(os.Args[i+1], "socket,id=shell,path=")
		}
	}
	conn, err := net.Dial("unix", path)
	if err != nil {
		os.Exit(3)
	}
	fmt.Fprintln(conn, "booting...")
	fmt.Fprintln(conn, "Spawning backdoor root shell...")
	// A minimal /etc/profile stand-in: the driver sources it.
	bash := exec.Command("bash", "--norc", "--noprofile")
	bash.Env = append(os.Environ(), "BASH_ENV=")
	bash.Stdin, bash.Stdout, bash.Stderr = conn, conn, os.Stderr
	bash.Run()
	os.Exit(0)
}

func fakeVM(t *testing.T) *vm {
	t.Helper()
	return &vm{
		name: "a",
		dir:  t.TempDir(),
		launch: func(_ string, args []string) *exec.Cmd {
			cmd := exec.Command(os.Args[0], append([]string{"-test.run=TestHelperVM", "--"}, args...)...)
			cmd.Env = append(os.Environ(), "DANDORI_FAKE_VM=1")
			return cmd
		},
	}
}

func TestVM(t *testing.T) {
	m := fakeVM(t)
	defer m.Stop()
	// stdout only; stderr is the console's, unless the command redirects it.
	status, out, err := m.Execute(context.Background(), "echo hello; echo lost >&2; { echo captured >&2; } 2>&1")
	if err != nil || status != 0 || out != "hello\ncaptured\n" {
		t.Fatalf("Execute = %d, %q, %v", status, out, err)
	}
	status, out, err = m.Execute(context.Background(), "echo bye; exit 7")
	if err != nil || status != 7 || out != "bye\n" {
		t.Fatalf("Execute = %d, %q, %v", status, out, err)
	}
	// A deadline kills the command in the guest.
	ctx, cancel := context.WithTimeout(context.Background(), 1500*time.Millisecond)
	defer cancel()
	start := time.Now()
	status, _, err = m.Execute(ctx, "sleep 30")
	if err != nil || status != 124 || time.Since(start) > 10*time.Second {
		t.Fatalf("Execute past its deadline = %d, %v after %s", status, err, time.Since(start))
	}
	// The shell still works after a killed command.
	if status, out, err := m.Execute(context.Background(), "echo again"); err != nil || status != 0 || out != "again\n" {
		t.Fatalf("Execute = %d, %q, %v", status, out, err)
	}
}

func TestVMExitsBeforeConnecting(t *testing.T) {
	m := &vm{name: "a", dir: t.TempDir(), launch: func(string, []string) *exec.Cmd { return exec.Command("false") }}
	if err := m.Start(); err == nil || !strings.Contains(err.Error(), "QEMU exited before connecting its shell") {
		t.Fatalf("Start = %v", err)
	}
}
