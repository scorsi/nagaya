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

## Amendment — 2026-12-03: nixpkgs' protoc plugins, code beside the protos

As built for kekkai (`//kekkai/proto`):

- The Rust code comes from nixpkgs' `protoc-gen-prost` and `protoc-gen-tonic`, run on the
  library's descriptor set (`protoc --descriptor_set_in`), not from a generator in the Cargo
  workspace: no generator code at all in the products. The price is that a workspace's prost
  and tonic follow the plugins of the root flake.lock's nixpkgs (kekkai moved to prost 0.14 and
  tonic 0.14, its ADR 0029 amendment 2026-12-03).
- The code lives at `<dir>/dandori-out/<name>/`, beside the protos, not under the root's
  `dandori-out/`: a crate is built from its Cargo workspace's directory only, so the code must
  sit inside it. A consumer includes it by a relative path; `dandori test` and `dandori gen`
  link it there in the working tree (a directory ignoring itself, held by a GC root), so cargo
  and editors find it too.
- The root flake's packages, until they come from dandori, make it the same way before cargo
  builds (kekkai's `nix/packages/rust-bin.nix`).
- Go is not done: `proto_library` refuses `languages = ["go"]` until a Go consumer of protos is
  a dandori target.
