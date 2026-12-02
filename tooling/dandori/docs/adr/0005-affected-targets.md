# ADR 0005 — Affected targets

Status: Accepted — 2026-12-02

## Context

Goal 2 (0001): know what a change affects without evaluating Nix.

## Decision

- `dandori affected [<base>]` reads every BUILD file (Starlark only, no Nix), lists the files
  changed between `<base>` (default: the merge base with `main`) and the working tree, maps each
  file to the targets whose `srcs` contain it, and adds their reverse dependencies.
- Changes outside any target's sources affect nothing, except:
  - a BUILD or `.star` file: the targets it defines, or every user of a changed rule;
  - `flake.lock` or a toolchain definition: every target using an input that changed;
  - a lockfile (`Cargo.lock`, `go.sum`, `pnpm-lock.yaml`): the targets of that workspace.
- `dandori test` (no argument) builds the affected test targets; `dandori test //kekkai/...`
  builds those of a subtree; `dandori test --all` everything.
- The answer is checked, not trusted: a target's derivation only sees its declared sources
  (0004), so an undeclared input fails the build instead of producing a stale cache hit.

## Consequences

- An edit to a README, an ADR or a root file affects no target, and `dandori test` returns
  immediately.
- `dandori query` exposes the graph (`deps`, `rdeps`, `owner <file>`), for agents and for the
  CI.
