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
  nix/flake-module.nix  the flake-parts module of the root flake (ADR 0003)
  docs/  README.md  CLAUDE.md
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

## Amendment — 2026-12-05: domains, platform and machines

Accepted — 2026-12-05.

### Context

Eighteen products sit side by side at the root, with kiso and sekkeizu among them. Since one flake
builds every output (ADR 0003), nothing tells a product from configuration any more, and nothing
shows which products serve the same concern. ADR 0003 also left kiso and sekkeizu as two directories
"until their dissolution into `platform/` and `machines/`".

### Decision

```
domains/<domain>/<p>/   a product, by concern:
                        network/        annai genkan hanko kekkai
                        observability/  hikyaku masu nisshi nenpyo yagura
                        storage/        azukari
                        forge/          kajiba oroshi koseki
                        personal/       rirekisho
libraries/<p>/          code shared by the domains, with no concern of its own: nuri
tooling/<p>/            the tools the repository itself is built and worked with: dandori kanna
                        shiori
nix/cargo-workspace.nix  the root Cargo workspace for the products' crane packages, next to it
platform/               configuration only: features/ flake/ shared/ infra/ scripts/
machines/<host>/        default.nix, secrets/, recovery.yaml; machines/hardware/ holds the
                        hardware modules
docs/  flake.nix  BUILD  WORKSPACE  Cargo.toml  Cargo.lock  .gitattributes  .sops.yaml …
```

- **A product's directory keeps the layout above**, whatever its domain: `domains/<d>/<p>/<p>-<role>/`,
  `<p>/proto/`, `<p>/fixtures/`, `<p>/nix/`… A product not yet written joins its domain when it
  comes; `nenpyo`, design documents only today, is already in its place.
- **`platform/features/` is flat**: one file, or one directory when it has scripts, `private/` or
  `secrets/`, per feature, whichever class it declares (`flake.modules.<class>.<name>`). It holds
  sekkeizu's features (the products' included, for now) and kiso's modules, which lose their
  `base/`, `home/`, `macos/` subdirectories. A host file lists feature names and nothing else, as
  today; the names do not change, since every module declares its own.
- **What was kiso's boundary is kept**: a feature that is not about the homelab (the shell, git,
  nix, ssh, tmux…) names no host, domain, tailnet, address or identity of it. kiso is no longer
  published on its own (its README already said "nothing to push or bump"), so the rule now guards
  the directory, not a repository.
- **`platform/flake/`** holds what builds the outputs of the machines (apps, checks, deployment),
  `platform/shared/` the values the features read (`owner.nix`, `network.nix`, the options they
  declare), `platform/infra/` the OpenTofu stacks, `platform/scripts/` the bootstrap and the git
  hooks. `platform/` is configuration, not tests: sekkeizu's checks stay where they are defined
  today, under `platform/flake/`, and keep their names in the root flake.
- **The two configurations merge, and their names go**. kiso's options (`owner`, `configDir`,
  `reposDir`, `stateVersions`…) and sekkeizu's (`persist`, `vms`, `observability`, `oroshi`…) were
  two namespaces, `kiso.*` and `sekkeizu.*`; they become one, `platform.*`, declared by the
  features that use them and read by the hosts. `kisoInputs`, kiso's closure over the consuming
  flake's inputs, becomes `inputs`: there is one flake. Neither name is left in a file of the tree.
  Two kinds of text keep theirs: a product's dated ADRs and commit messages, which record what
  was, and the names of the GitHub repositories that were (`github.com/scorsi/sekkeizu`).
- **BUILD labels follow the path**: `//domains/network/kekkai/proto`, `//tooling/dandori/rules:go.nix`.
  dandori's default visibility, "the product", becomes the directory under `domains/<domain>/`,
  and the top-level directory under `libraries/` and `tooling`. dandori finds its primitive under
  `tooling/dandori/rules/` and names a derivation after its product's directory: it works from the
  commit that rewrites the paths, not before.
- **Go module paths do not change** (`github.com/scorsi/<product>` is declared in each `go.mod`),
  nor do the binaries, packages, modules and output names (ADR 0002, ADR 0003).

### Mapping

Every tracked file, by rule; the first matching rule wins. A whole directory moves when the rule
gives a directory: its content keeps its relative paths.

| From | To |
|---|---|
| `annai/`, `genkan/`, `hanko/`, `kekkai/` | `domains/network/<p>/` |
| `hikyaku/`, `masu/`, `nisshi/`, `nenpyo/`, `yagura/` | `domains/observability/<p>/` |
| `azukari/` | `domains/storage/azukari/` |
| `kajiba/`, `oroshi/`, `koseki/` | `domains/forge/<p>/` |
| `rirekisho/` | `domains/personal/rirekisho/` |
| `nuri/` (whole tree, `nix/flake-module.nix` included) | `libraries/nuri/` |
| `dandori/`, `kanna/`, `shiori/` | `tooling/<p>/` |
| `nix/cargo-workspace.nix` | unchanged: it describes the root Cargo workspace and stays beside it (first moved under `tooling/`, put back in the commit that follows) |
| `kiso/modules/base/{home-manager,nix,owner,secrets}.nix` | `platform/features/` |
| `kiso/modules/home/{cli,fish,git,kanna,nushell,pay-respects,ssh,theme,tmux}.nix` | `platform/features/` |
| `kiso/modules/macos/{defaults,homebrew}.nix` | `platform/features/` |
| `kiso/modules/flake/{apps,darwin-configurations,systems,tooling}.nix` | `platform/flake/` |
| `kiso/modules/meta/options.nix` | `platform/shared/options.nix` |
| `kiso/.gitignore` | `platform/.gitignore`, merged with sekkeizu's |
| `kiso/README.md`, `kiso/CLAUDE.md` | merged into `platform/README.md`, `platform/CLAUDE.md` |
| `kiso/flake-module.nix` | `platform/flake-module.nix`, deleted next (its two imports go to the root `flake.nix`) |
| `sekkeizu/features/*` | `platform/features/*` (unchanged below) |
| `sekkeizu/flake/*` | `platform/flake/*`, but `apps.nix` becomes `apps-hosts.nix` |
| `sekkeizu/shared/*` | `platform/shared/*` (`private/` and `secrets/` included) |
| `sekkeizu/infra/*` | `platform/infra/*` |
| `sekkeizu/scripts/*` | `platform/scripts/*` |
| `sekkeizu/hardware/*` | `machines/hardware/*` |
| `sekkeizu/hosts/<host>/*` | `machines/<host>/*` (`default.nix`, `secrets/`, `recovery.yaml`) |
| `sekkeizu/.gitattributes` | `.gitattributes` |
| `sekkeizu/.sops.yaml` | `.sops.yaml` |
| `sekkeizu/.envrc` | `platform/.envrc` |
| `sekkeizu/README.md`, `sekkeizu/CLAUDE.md` | `platform/README.md`, `platform/CLAUDE.md` |
| `docs/`, `BUILD`, `WORKSPACE`, `Cargo.toml`, `Cargo.lock`, `flake.nix`, `flake.lock`, `.gitignore`, `.luarc.json`, `README.md`, `CLAUDE.md` | unchanged |

`koseki/` keeps its own `.gitattributes` and `.sops.yaml`: their patterns are relative to its
directory, which moves as a whole. No file name collides between `kiso/modules` and
`sekkeizu/features`, or between their `flake/` directories, but `apps.nix`: kiso's keeps the name
(the `switch`, `check` and `fmt` apps), sekkeizu's takes `apps-hosts.nix` (`set-autologin-password`,
`rekey-host`).

The two sekkeizu files that must land at the root, not under `platform/`, are those a tool looks
for upwards from a file's directory: sops stops at the first `.sops.yaml` above a secrets file, and
`machines/` is not under `platform/`; git reads `.gitattributes` along the same walk.

### What moves without changing, and what is rewritten after

Only paths move in the history. The files below change content, in one commit after the rewrite:

- The root `flake.nix`: the eighteen imports by their new paths, kiso's two imports in their place.
- `Cargo.toml`'s members; `nix/cargo-workspace.nix`'s sources and the five Rust products'
  `nix/` files that read it.
- BUILD labels in every BUILD file and every file naming a label (148 files).
- `.gitattributes`: `hosts/*/recovery.yaml` becomes `machines/*/recovery.yaml`. The rules for
  `**/secrets/**` and `**/private/**` match any depth and stay.
- `.sops.yaml`: the six `creation_rules`, whose regular expressions name `hosts/`, `features/` and
  `shared/`.
- `core.hooksPath` in each clone (`platform/scripts/hooks`), and the paths the hook, the bootstrap
  and the deployment scripts print or read.
- `kiso.*` and `sekkeizu.*` become `platform.*` wherever they are read or declared, the encrypted
  `private/` files included (they are edited in an unlocked clone, and committed encrypted again);
  `kisoInputs` becomes `inputs`; the identifiers named after sekkeizu at runtime follow
  (`sekkeizu-switch-<date>`, `/run/sekkeizu-deploy`, the provision units of forgejo's test).
- `../kiso`, `../sekkeizu` and `../kanna` where they are named in files and comments.
- The `CLAUDE.md` and `README.md` files: the root's, `platform/`'s (sekkeizu's, with kiso's merged
  in) and each product's, where they name a path.

Relative paths between two products do not change: hikyaku reads masu's and nisshi's protos and
fixtures, and all three are in `domains/observability/`. `nix develop ..#<p>` from a product's
directory keeps working (`..` is its domain or group), and is left as is.

### History

The paths are renamed over the whole history in one `git filter-repo` pass, on a fresh clone with a
`git bundle` saved first. The rules above are one-to-one renames but three: in the history kiso's
`README.md`, `CLAUDE.md` and `.gitignore` are renamed apart (`platform/README-kiso.md`…) and
`kiso/flake-module.nix` lands as `platform/flake-module.nix`; the commit that follows merges the
three, deletes the module and changes the files listed above. What proves the rewrite: the set of
blobs is the same before and after (git-crypt files stay ciphertext), every commit is still there,
merges included.

### Consequences

- History is readable without `--follow`: `git log -- domains/network/kekkai` shows kekkai's, from
  its own repository onwards.
- The commits before the rewrite do not build: their files reference paths that no longer exist.
  In their checkouts, `recovery.yaml` files are not covered by the `.gitattributes` of their time
  and appear as ciphertext. Accepted.
- Labels are longer (`//domains/observability/hikyaku/hikyaku-agent`).
- jiban and ishizue are not evaluated by the machine that makes the change (ADR 0003): their
  files move with the others and are verified at their next switch.
- Every clone sets `core.hooksPath` again once; the root's `.git-crypt` status is unchanged.
- The rewrite keeps the commit messages: scopes such as `feat(sekkeizu)` name what the directory
  was at the time.
