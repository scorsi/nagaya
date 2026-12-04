# nagaya — notes for AI assistants

See [README.md](README.md) for the layout. Each product has its own `CLAUDE.md` with its own rules
(loaded when working in its directory); this file only holds the rules that cut across products.

## Verification: dandori, then the root flake's checks

Products move from the root flake's checks to dandori targets one by one (dandori ADR 0008).
A product with BUILD files and no `<product>-*` root check (hikyaku, kekkai, masu, nisshi,
oroshi) is verified by dandori only; the others by their root checks (Nix section below).

- Use `./result-packages.x86_64-linux.dandori/bin/dandori` from the root; rebuild it
  (`nix build -o result-packages.x86_64-linux.dandori .#packages.x86_64-linux.dandori`) after
  any change to dandori's Go code.
- `dandori test` builds the targets a change affects (against the merge base with `main`);
  `dandori test //<product>/...` all of a product's, `--all` every target. Each build runs
  memory-capped with a timeout; only the run's exit status proves success.
- Generated code (protos) is never committed: `dandori gen` links it into
  `<dir>/dandori-out/`, which `cargo` needs before building a crate that includes it.
- `dandori fmt` formats BUILD files and every `-fmt` target's files (`--check` to verify).
- Every new check gets a counter-test: a change that must make it fail, then restored.
- Two agents on one working tree serialize heavy commands (`dandori`, `nix build`, `cargo`)
  with `flock /tmp/nagaya-dandori.lock`: `dandori-out/` is shared and RAM is limited.

## Product layout (ADR 0002)

- Crates in `<p>/<p>-<role>/` (`-core`, `-cli`, `-store`, `-agent`, `-testkit`...), one per
  directory, even for a single-crate product; directory, Cargo package and target share the name,
  binaries keep theirs through `[[bin]]`.
- `nix/` is configuration only (modules in `nix/modules/`, packages, overlay); tests live in
  `tests/<test>/`, one per directory whatever their kind, shared helpers in `tests/common/`;
  shared test data in `fixtures/`; a crate's own tests stay in the crate.
- A `-testkit` crate has a test target only for logic it reimplements itself.

## Nix

- Run every `nix` command from the repo root. Never `nix flake update`, `nix flake lock` or
  `nix develop` inside a product directory: it would create a stray per-product `flake.lock`.
  Use `nix develop .#<product>` from the root; lock updates happen once, at the root.
- Format one product with `nix run ..#<product>-fmt` from its directory, never `nix fmt` there.
- A new external input is declared in the root `flake.nix` and followed by the sub-flakes that
  use it. A product reaches another one through the root, never through its own URL.
- Never evaluate or build many checks in one `nix` process: evaluating all the NixOS VM tests
  needs ~12 GB and OOM-kills the laptop. Build per product, memory-capped and with a timeout:

  ```sh
  timeout 3600 systemd-run --user --scope -p MemoryMax=8G -p MemorySwapMax=2G \
    nix build --max-jobs 2 --cores 6 --keep-going -o result-hikyaku-treefmt \
    .#checks.x86_64-linux.hikyaku-treefmt
  ```

  Listing names is cheap: `nix eval .#checks.x86_64-linux --apply builtins.attrNames`.
- Use `-o <gcroot>`, not `--no-link`, when a result must be kept: nix-gc runs nightly.
- Only the exit status of `nix build --keep-going` proves success. A failed build can leave a
  stray output directory: check with `nix-store --check-validity <path>` or `nix path-info <path>`,
  never `test -e`.
- In a sub-flake, `self` (and another product's input, `"${masu}/…"`) is a subdirectory of the
  whole repository's source: anything interpolating it rebuilds on every commit anywhere in the
  repo. Take sources through `lib.fileset` or a path literal (`./fixtures`, copied alone), and
  another product's files through its `lib` (`masu.lib.proto`); treefmt checks set `projectRoot`.
- `nu tools/checks-drv.nu <rev|snapshot.json> [<rev>|.]` lists the checks whose drvPath differs
  between two states (per product, memory-capped): what a change makes rebuild.

## Workspaces

- Rust: one Cargo workspace at the root (`Cargo.toml`, `Cargo.lock`, ADR 0001) for hikyaku, masu
  and nisshi; kekkai, oroshi and kajiba keep their own until they join it. A crate of another
  product is a workspace dependency, never a cross-workspace `path`. Run `cargo` from anywhere in
  a member, after `dandori gen` (generated protos).
- Go: one module per product, paths `github.com/scorsi/<product>`. pnpm: one workspace per
  product until its switch (ADR 0001).

## Secrets

- Never reference this repository as a plain path flake (`builtins.getFlake "/…/nagaya"`,
  `path:/…/nagaya`, `nix eval --expr` on `./.`): the `path:` fetcher copies `.git`, git-crypt
  key included, into the world-readable `/nix/store`. Use `.#…`, `git+file://…` or `self`.

- git-crypt (one key) encrypts what `sekkeizu/.gitattributes` and `koseki/.gitattributes` declare;
  sops rules are in `sekkeizu/.sops.yaml`. Never commit a secret in clear, never bypass the
  pre-commit hook (`core.hooksPath=sekkeizu/scripts/hooks`, it refuses git-crypt files in clear).

## Git

- Commit messages follow Conventional Commits, the product as scope: `type(product): what`,
  short, imperative, lowercase (`test(kajiba): stop the git sockets in outage tests`). Several
  products: `refactor(kekkai,masu): ...`; repo-wide: no scope (`build: ...`).
- No `Co-Authored-By` trailer.
- No CI: verification is dandori and the per-product builds above.
