# ADR 0001 — Shared lockfiles per language

Status: Accepted — 2026-12-02; Cargo switch 2026-12-04 (every product but kajiba)

## Context

At the migration, each product kept its own Cargo, Go and pnpm workspace and lockfile, and
sharing a crate across products meant a `path` dependency between workspaces. Products keep
sharing more (protos, clients of masu and nisshi, common crates), and each one resolves and
compiles its own copy of the same third-party dependencies.

## Options considered

- One workspace per product (today): independent upgrades, but third-party dependencies
  resolved and built once per product, and cross-product crates pulled in by path.
- One workspace and one lockfile per language for the whole repository.

## Decision

- **One Cargo workspace and one `Cargo.lock`** for every Rust crate of the repository, and **one
  pnpm workspace and `pnpm-lock.yaml`** for every package. A crate or package is used by another
  product as a workspace member, never through a cross-workspace path.
- Go keeps one module per product (`github.com/scorsi/<product>`); a `go.work` at the root may
  tie them later if sharing Go packages across products becomes common.
- The switch happens **after dandori's pilot** (dandori ADR 0008): with dandori's per-crate
  derivations (dandori ADR 0004) a shared lockfile compiles every third-party crate once for the
  repository, while today's per-workspace crane builds would rebuild every Rust product on any
  edit.

## Consequences

- One version of each third-party dependency across products: an upgrade is made once, and can
  break several products at once; dandori's affected targets (dandori ADR 0005) show which.
- The root `CLAUDE.md` rule "one workspace per product" changes when the switch is made.

## Amendment — 2026-12-04: the Cargo switch, product by product

The root `Cargo.toml` and `Cargo.lock` hold hikyaku, masu and nisshi, the three products that
share protos and fixtures; kekkai, oroshi and kajiba keep their own workspace until they join.
Their three lockfiles were merged (versions kept where one product had locked them), hikyaku
moved to masu's and nisshi's prost 0.14, toml 1 and zstd 0.14 with no source change, and the
generated code of one product's protos is included by another's crate by path, under cargo as
under dandori (each crate is built from a repository-shaped tree, dandori ADR 0012).

The products' crane packages, until they are dandori targets, are built from the whole workspace
(`nix/cargo-workspace.nix`): an edit in one product rebuilds the others' packages, the price
this ADR's Decision foresaw for crane; the tests are dandori targets, not part of the packages.

kekkai and oroshi joined the same day, with the product layout (ADR 0002): their lockfiles
merged in, kekkai's crates keeping edition 2021, every member its literal version (one per
product, checked by its `tests/versions`). Only kajiba keeps its own workspace. The lock still
holds a few second versions (axum and tower 0.7/0.4 for oroshi against tonic 0.14's 0.8/0.5, toml
0.9 and 1): aligning them is each product's upgrade to make.
