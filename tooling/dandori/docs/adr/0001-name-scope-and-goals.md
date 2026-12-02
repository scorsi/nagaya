# ADR 0001 — Name, scope and goals

Status: Accepted — 2026-12-02

## Context

nagaya gathers every product of the homelab in one repository, built by one root flake with one
lock. Each product exposes its checks through the root flake, and verifying a change means
building them. On 2026-12-02 that cost about 35 minutes after commits that changed nothing a
check depends on (a re-signing, a root `CLAUDE.md` edit), for three reasons:

- sources too coarse: in a sub-flake, `self` is a subdirectory of the whole repository's source,
  so anything interpolating it changes on every commit anywhere;
- evaluation: knowing what to build means evaluating every check, one `nix eval` each, and
  kajiba's 44 checks alone exceed 8 GB when evaluated together;
- per-workspace granularity: one `cargo test` derivation per workspace, so touching one crate
  reruns every test of the product, and `build.rs` regenerates the protos each time.

The repository keeps growing (more products, Elixir coming, more cross-product dependencies),
and every agent working in it verifies its changes. Running everything is not sustainable.

## Options considered

- Keep the flake checks as they are and run everything: what hurts today.
- Bazel or Buck2: fine-grained action cache and affected-target queries, but weak or missing
  rules for Zig, Nim and Elixir, toolchains to bring from Nix anyway, and NixOS hosts and system
  tests that stay in Nix: two build systems.
- Per-directory `default.nix` files (TVL depot's `readTree`): simple, but the graph is only known
  after evaluating Nix, which is precisely the bottleneck.
- A small tool of our own, reading declarative BUILD files and driving Nix.

## Decision

**dandori** (段取り, the preparation and ordering of the work) is the repository's build graph and
test runner. It lives in this repository, as a top-level product, because it only serves this
repository and its rules evolve with the products.

Goals, in order:

1. **Never run what cannot have changed.** A change reruns exactly the targets whose declared
   inputs changed, and their dependents.
2. **Know what is affected without evaluating Nix.** The graph comes from BUILD files, read in
   milliseconds; Nix is evaluated only for affected targets.
3. **Fine-grained, shared cache.** One target per crate, per test, per generated artifact; results
   cached by Nix and shared through oroshi.
4. **One command for every agent and every machine**: `dandori test` verifies a change.

Non-goals: replacing Nix, compatibility with Bazel or Buck2, being usable outside nagaya.

## Consequences

- Every product gets BUILD files (0003); they are maintained mostly by agents.
- Nix stays the execution and cache engine (0004); the root flake keeps working during the
  migration and the checks it exposes move to dandori targets product by product (0008).
