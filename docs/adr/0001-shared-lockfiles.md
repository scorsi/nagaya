# ADR 0001 — Shared lockfiles per language

Status: Accepted — 2026-12-02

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
