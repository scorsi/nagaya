# nagaya — notes for AI assistants

See [README.md](README.md) for the layout. Each product has its own `CLAUDE.md` with its own rules
(loaded when working in its directory); this file only holds the rules that cut across products.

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

- One Cargo/Go/pnpm workspace per product, no global one. Sharing a crate across products is a
  `path` dependency between workspaces. Go module paths stay `github.com/scorsi/<product>`.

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
- No CI: verification is the per-product builds above.
