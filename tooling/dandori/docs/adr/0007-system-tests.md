# ADR 0007 — System tests

Status: Accepted — 2026-12-02

## Context

Products test their services on real NixOS machines with `nixosTest`: QEMU VMs booted for each
test, driven by Python scripts, because the framework imposes it. The owner would rather not
write Python, VMs take tens of seconds to boot, and most tests only need systemd, a network and
the service, not a kernel of their own.

## Options considered

- Keep `nixosTest` and Python.
- Keep NixOS to build the machines, replace the driver: test scripts in another language, run
  against containers or VMs.
- Leave NixOS for tests (plain processes): loses testing the actual modules that get deployed.

## Decision

- NixOS still **builds the machines** from the product's real module: what is tested is what is
  deployed.
- dandori's **`system_test`** rule runs them as **`systemd-nspawn` containers** by default
  (boot in about a second, a private network between machines), and as **QEMU VMs** only when
  the test needs its own kernel, boot or low-level networking (`backend = "vm"`).
- Test scripts are written in **Lua**, run by the driver itself: dandori embeds a Lua VM
  (`gopher-lua`, Lua 5.1 in pure Go), so a test has no compile step and calls the driver
  directly. They are typed through **LuaLS annotations**: dandori ships a `---@meta` definition
  file of the driver's API, and `lua-language-server --check` runs as a lint target, so a typo
  fails before any machine starts. The driver library lives in this repository: start machines, wait for units and ports, run commands,
  assert, collect logs. The driver is the same for both backends.
- A `system_test` is a target like any other (0004): cached when its machines and script are
  unchanged.

## Consequences

- Existing `nixosTest`s keep running through the root flake until each one is ported; porting
  is per test, product by product (0008).
- Tests that rely on nspawn must not need what containers lack (kernel modules, real
  `/dev`); those declare `backend = "vm"`.
