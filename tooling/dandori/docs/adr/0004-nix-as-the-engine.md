# ADR 0004 — Nix as the execution and cache engine

Status: Accepted — 2026-12-02

## Context

Building and testing need a sandbox, toolchains for every language, a cache keyed by inputs and a
cache shared between machines. Nix already provides all four, and the NixOS hosts stay in Nix
whatever dandori does.

## Options considered

- Execute actions ourselves (Bazel-style): sandboxing, toolchains and a remote cache to write.
- Generate derivations and let Nix build them.

## Decision

- dandori **generates one derivation per target**. Its inputs are exactly: the declared sources,
  copied by content (`builtins.path` with a filter, or a `lib.fileset`, never `self` or an
  unfiltered directory), the outputs of its `deps`, and toolchains from the root `flake.lock`.
  Nothing else: no git revision, no commit date, no repository root.
- **A test target's output is the proof it passed.** Its derivation runs the tests; Nix caches
  the result, so an unchanged test never reruns, on any machine that can substitute it.
- **Granularity**: third-party dependencies are always their own derivations, keyed by the
  lockfile; below that, a target is cut where compilation is slow, and elsewhere keeps the
  language's natural unit and splits only its tests:

  | Language | Third-party dependencies | Compilation unit | Test unit |
  |---|---|---|---|
  | Rust | one derivation per crate | **crate** | crate |
  | Go | `vendor`, keyed by `go.sum` | module | package |
  | pnpm | pnpm store, keyed by `pnpm-lock.yaml` | package (bundlers are whole-program) | package |
  | Nim | nimble lock | binary | test binary |
  | Elixir | `mix.lock` | app | app |
  | Zig | `build.zig.zon` | project | `zig build` step |

  Refining a language's granularity later changes the generated derivations, never the BUILD
  files.
- **Rust: one derivation per crate.** dandori reads the resolved graph from `cargo metadata`
  (crates, enabled features, targets, build scripts) and generates `buildRustCrate` derivations,
  as crate2nix does, with nixpkgs' `defaultCrateOverrides` plus our own for crates that need
  them. A crate shared between products, and every third-party crate, is compiled once for the
  whole repository. A workspace-wide crane build is not kept: with a lockfile shared across
  products (nagaya ADR 0001) it would rebuild every Rust product on any edit.
- **`proto_library`** generates code once and its consumers depend on it, so `build.rs` no
  longer runs `protoc`.
- **Zig is postponed**: annai keeps its current build until more Zig products arrive; their
  rule, and whether to cut finer than a project, are decided then.
- Generated Nix lives under `dandori-out/` (git-ignored), written by dandori and imported by a
  thin entry point; it is never edited by hand and never committed.
- Values that change per commit (`configurationRevision`, zone serials from the commit date)
  never reach a test target; deployment injects them, tests use fixed values.

## Consequences

- Per-crate compilation loses nothing against today's Nix builds, which are not incremental
  either; the local edit loop keeps using `cargo` directly, with its incremental cache.
- `buildRustCrate` is not cargo: a crate that builds with cargo may need an override. Each one is
  written once, next to the Rust rule.
- The root flake's `checks` become thin wrappers over dandori targets during the migration, then
  disappear (0008).
