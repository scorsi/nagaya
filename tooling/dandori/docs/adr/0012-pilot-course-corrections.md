# ADR 0012 — Pilot course corrections

Status: Accepted — 2026-12-03

## Context

With kekkai's crates built one derivation each (ADR 0011, interim), three points of ADRs 0004,
0007 and 0008 needed deciding again.

## Decision

- **`proto_library` stays** (ADR 0004), in the form of a macro in the protos' own BUILD file:
  `proto_library(name, srcs, languages = ["rust", "go"])` makes the `.proto` target (protoc
  run once, descriptor set) and one generated-code target per language (`:<name>-rust`,
  `:<name>-go`); a consumer depends on its language's target and no `build.rs` runs protoc.
  The Rust generator is a member of the Cargo workspace, so the generated code uses the
  workspace's prost and tonic, exactly once the workspace is shared (nagaya ADR 0001); the Go
  plugin is pinned in the consumer's `go.mod`. Products' code moves accordingly (kekkai-control
  loses its `build.rs`, its generated Rust staying uncommitted as kekkai's ADR 0023 requires).
- **No transitional `nixos_test` rule**: VM tests port straight to `system_test` (ADR 0007),
  kekkai's `two-nodes` first; the others stay root flake checks until ported.
- **The root flake's checks are not turned into wrappers** (ADR 0008, steps 3 and 5): a flake
  cannot see dandori's targets, which `dandori-out/` describes, generated outside Nix and
  ignored by git; generating them inside the flake (import from derivation) would bring back
  the evaluation ADR 0001 removes. A product's checks stay as they are until dandori covers
  them, then are deleted; the root flake ends with no product checks.

## Consequences

- During the migration, a product is verified twice (its checks and its targets); agents use
  `dandori test`.
- ADR 0011's step 3 compares once kekkai's checks are covered by targets, not wrapped.
