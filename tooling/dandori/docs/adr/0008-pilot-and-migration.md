# ADR 0008 — Pilot and migration

Status: Accepted — 2026-12-02

## Context

dandori replaces how every product is verified; it must prove its gain on one product before
spreading, without breaking the root flake in between.

## Decision

1. **Baseline**, measured before any change, on kekkai: time and builds of its checks after (a)
   an edit in one crate, (b) an edit in a README, (c) no change; the same for a commit touching
   another product.
2. **Bootstrap**: dandori reads BUILD files, prints the graph, computes affected targets
   (0005), generates derivations (0004) and builds them (0006). It is itself the first product
   with BUILD files.
3. **Pilot on kekkai**: BUILD files for its crates, per-crate tests, `proto_library` for its
   protos, one system test ported to the new driver (0007). The root flake's kekkai checks
   become wrappers over the targets. Measure again against the baseline.
4. **Decision point**: the owner decides from the numbers whether to continue as designed.
5. **Migration**, product by product, the root flake's checks shrinking accordingly; the
   repository's `CLAUDE.md` then tells agents to run `dandori test` instead of building checks.

## Consequences

- Until a product is migrated, its checks run as today.
- `tools/checks-drv` (what a change rebuilds, by comparing drvPaths) is the reference during the
  pilot: `dandori affected` must agree with it, which checks that BUILD files declare every
  input. It is deleted with the root flake's last checks.
- The measurements of steps 1 and 3 are recorded in this ADR's successor.
