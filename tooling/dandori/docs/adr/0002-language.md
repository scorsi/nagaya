# ADR 0002 — Language

Status: Accepted — 2026-12-02

## Context

dandori embeds a Starlark interpreter (0003) and is otherwise ordinary code: a graph, git
diffs, file hashing, generating Nix, driving subprocesses. The repository already holds Rust,
Go, Zig, Nim and TypeScript; the owner prefers a language simple to write.

## Options considered

- **Go**, with `go.starlark.net`: the reference Starlark implementation, mature, small to embed.
  Simple to write, fast to compile, already used by azukari, genkan and hanko.
- **Rust**, with `starlark-rust` (Buck2's interpreter): works, heavier to write for a tool of
  this kind.
- **Nim** or **Lua**: no Starlark interpreter; writing one, or binding Go's through FFI, costs
  more than the whole tool.

## Decision

**Go**, with `go.starlark.net`, standard library first. One binary, `dandori`, its own Go module
and workspace like every product (module path `github.com/scorsi/dandori`, as for the other Go
products), built by Nix like the rest.

## Consequences

- dandori itself is built and tested by dandori once bootstrapped; until then by a flake check.
- The tool stays small: no plugin system; rules are Starlark files in the repository (0003).
