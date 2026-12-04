# ADR 0002 — Product layout and crate names

Status: Accepted — 2026-12-04

## Context

kekkai, masu, nisshi, oroshi and hikyaku moved onto dandori one at a time, partly by different
agents, and each one settled its own layout: NixOS modules at `//masu:modules`,
`//nisshi/nix:module` or `//kekkai/nix/modules`; module evaluations in `nix/modules-eval/`,
`nix/tests/` or `nix:module-checks`; tests under `nix/`, next to a crate or at the root; a crate
at its product's root (hikyaku) and crates named after the product alone (`masu/masu`, a CLI).
The next products would add their own variants, and every reader has to learn each one.

## Decision

Every product follows one layout:

```
<p>/
  <p>-<role>/       one crate per directory, always, even for a single-crate product
  proto/            protos (proto_library), when the product has some
  fixtures/         test data shared by several targets: //<p>/fixtures:<name>
  nix/              the product's configuration only: modules/, package.nix, overlay, perSystem
  tests/common/     what several tests share (common.lua, machines like nat.nix)
  tests/<test>/     one test per directory, whatever its kind: system_test, nix_test, sh_test
  BUILD             `flake`: nixfmt over the .nix files no other target holds
  docs/  flake.nix  README.md  CLAUDE.md
```

- **`nix/` is configuration, not tests.** A product's tests live in `tests/<test>/`, labelled
  `//<p>/tests/<test>`; a crate's own tests stay in the crate (`src/`, `tests/`, as cargo wants).
- **Crate names**: the directory, the Cargo package and the dandori target are one name,
  `<product>-<role>`: `-core` (library), `-cli`, `-store`, `-query`, `-node`, `-agent`,
  `-testkit`... Binaries keep the names users and modules know, through `[[bin]]`
  (`masu-cli` builds `masu`). kajiba already follows it.
- **Testkits**: a `-testkit` crate holds the tools tests run, never deployed. It has a test target
  only for logic it reimplements itself (a hand-written decoder, an encoding): a test whose tool
  is wrong proves nothing. One role, one binary name per product: `<p>-testpush` for the test
  pushers.
- **One version per product**: its crates (and `VERSION`, if any) declare one version, checked by
  a `cargo_versions_test` at `tests/versions/` over its root `manifests` files target.
- Products' own ADRs that fix crate names are amended to point here.

## Consequences

- Renames: kekkai's CLI package `kekkai`→`kekkai-cli`, `kekkai/fuzz`→`kekkai/kekkai-fuzz`,
  `masu/masu`→`masu/masu-cli`, `masu/masu-pusher`→`masu/masu-testkit` (binary `masu-testpush`),
  `nisshi/nisshi`→`nisshi/nisshi-cli`, `nisshi/nisshi-testpush`→`nisshi/nisshi-testkit`,
  `hikyaku`→`hikyaku/hikyaku-agent`; tests move from `system-tests/` and `nix/` to `tests/`.
- Labels change once; nothing deployed does (binaries, packages and modules keep their names).
- The products still to migrate start from this layout.
