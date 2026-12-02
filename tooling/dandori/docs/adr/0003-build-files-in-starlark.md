# ADR 0003 — BUILD files in Starlark

Status: Accepted — 2026-12-02

## Context

The graph must be known without evaluating Nix (0001), declared next to the code, and easy for
agents to maintain. Starlark is deterministic, hermetic (no I/O, no clock, no environment) and
well known from Bazel and Buck2.

## Options considered

- Starlark BUILD files.
- Nix files per directory: the graph needs a Nix evaluation.
- TOML or YAML: no functions, so no shared macros; every target spelled out.
- Lua: neither hermetic nor deterministic by default.

## Decision

- A directory with targets has a **`BUILD`** file in Starlark. A target is addressed
  `//<path>:<name>` from the repository root; `:<name>` within the same file.
- Every target declares **`srcs`** (files or globs, relative to its directory) and **`deps`**
  (other targets). Globs are expanded by dandori, never by Nix. A target can read nothing it did
  not declare: the generated derivation only receives declared sources (0004), so a forgotten
  file fails the build instead of escaping the cache.
- **`visibility`** limits who may depend on a target; the default is the product.
- Rules are Starlark functions defined in the repository, under `dandori/rules/`, loaded with
  `load("//dandori/rules:rust.star", "rust_library")`. Products may define macros in their own
  `.star` files. dandori's Go code knows only the primitive every rule ends in: a target with a
  kind, sources, dependencies and a Nix builder (0004).
- First rules: `rust_library`, `rust_binary`, `rust_test`, `go_library`, `go_binary`, `go_test`,
  `proto_library` (generated code as its own target), `system_test` (0007), `nixos_host`;
  Zig, Nim, pnpm and Elixir rules come with the first product that needs them.
- Names follow Bazel's conventions where they exist (`srcs`, `deps`, `data`, `visibility`), for
  familiarity only: **no compatibility with Bazel or Buck2 is sought**.
- `dandori fmt` formats BUILD files; an unformatted BUILD file fails `dandori test`.

## Consequences

- Dependencies inside a product duplicate what `Cargo.toml` or `go.mod` already say. dandori
  checks the two agree (a `rust_library`'s `deps` match its `Cargo.toml` workspace paths) rather
  than generating one from the other, so a mismatch fails loudly.
- Third-party dependencies stay in `Cargo.lock`, `go.sum`, `pnpm-lock.yaml` and the root
  `flake.lock`; BUILD files never list them.
