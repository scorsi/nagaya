# nagaya (長屋)

The row house: the homelab's monorepo. Every product lives in its own directory, grouped by
concern under `domains/` (in `libraries/` when it serves them all, in `tooling/` when it serves
the repository itself), with its full history imported from its former repository; `platform/`
configures the machines that run them (ADR 0002).

## Products

| Directory | What it is |
|---|---|
| [domains/network/annai](domains/network/annai) | 案内, guidance — DNS server for the homelab. Zig. |
| [domains/storage/azukari](domains/storage/azukari) | 預かり, kept in custody — store for the homelab's data, starting with backups. Go. |
| [tooling/dandori](tooling/dandori) | 段取り, the preparation and ordering of the work — build graph and test runner: BUILD files in Starlark, affected targets. Go. |
| [domains/network/genkan](domains/network/genkan) | 玄関, the entrance — reverse proxy: hostname routing, static files, TLS, SNI passthrough. Go. |
| [domains/network/hanko](domains/network/hanko) | 判子, the seal — certificate service: Let's Encrypt today, SPIFFE identities later. Go. |
| [domains/observability/hikyaku](domains/observability/hikyaku) | 飛脚 — node agent of the observability stack: scrapes, logs, durable spool, push. Rust. |
| [domains/forge/kajiba](domains/forge/kajiba) | 鍛冶場, the forge — self-hosted git forge: hosting, CI, mirroring, web UI, CLI. Rust + pnpm. |
| [tooling/kanna](tooling/kanna) | 鉋, the plane — Neovim and its Lua config. |
| [domains/network/kekkai](domains/network/kekkai) | 結界, the barrier — small authenticated overlay network (Noise tunnels, lighthouses, relays). Rust. |
| [domains/forge/koseki](domains/forge/koseki) | 戸籍 — registry of repositories in OpenTofu. Being retired. |
| [domains/observability/masu](domains/observability/masu) | 枡 — metric store of the observability stack; owns the metric convention. Rust. |
| [domains/observability/nenpyo](domains/observability/nenpyo) | 年表 — event store of the observability stack. Design docs only, no flake yet. |
| [domains/observability/nisshi](domains/observability/nisshi) | 日誌, the logbook — log store of the observability stack; owns the log schema. Rust. |
| [libraries/nuri](libraries/nuri) | 塗り, the finishing coat — Yukiyo, the owner's colour palette. Nim. |
| [domains/forge/oroshi](domains/forge/oroshi) | 卸, wholesale — package registry, Nix binary cache first. Rust. |
| [domains/personal/rirekisho](domains/personal/rirekisho) | 履歴書, the résumé — static site (Astro + Svelte) and its PDF. |
| [tooling/shiori](tooling/shiori) | 栞, the bookmark — Starship-style status line for Claude Code. Nim. |
| [domains/observability/yagura](domains/observability/yagura) | 櫓 — UI of the observability stack. pnpm. |

## Platform and machines

`platform/` is the configuration of every machine: `features/` (one file or directory per
feature), `flake/` (apps and checks), `shared/` (the values the features read), `infra/`
(OpenTofu), `scripts/` (bootstrap, git hooks); `machines/<host>/` holds a host's identity and
secrets, `machines/hardware/` the hardware modules. Hosts: `jiban` (nix-darwin, Mac Mini), and
NixOS `ishizue` (VM on jiban), `torii-cdg` (Vultr, Paris), `hashira-01`, `hashira-02` (home LAN),
`shosai` (laptop). See [platform/README.md](platform/README.md).

## One flake, one lock

- The root [flake.nix](flake.nix) is the only flake (ADR 0003): it declares every external input
  once, and [flake.lock](flake.lock) is the only lock. Each product exposes its outputs from
  `<p>/nix/flake-module.nix`, a flake-parts module: `packages.<p>`, `checks.<p>-<name>`,
  `devShells.<p>`, `nixosModules.<p>`, `lib.<p>`… A product reaches another through the root
  (`inputs.self.lib.masu.proto`).
- One Cargo workspace for every product but kajiba; one Go module per product, paths
  `github.com/scorsi/<product>`; one pnpm workspace per product (ADR 0001).

```sh
nix eval .#packages.x86_64-linux --apply builtins.attrNames   # what can be built
nix build .#kekkai                                            # a product's package
nix build .#checks.x86_64-linux.kajiba-treefmt                # one check
nix develop .#kekkai                                          # a product's dev shell
nix fmt                                                       # the root formatter (nixfmt-tree)
```

Run them from the repo root. Formatting a product is `dandori fmt`; building many checks at once
needs a lot of memory: see [CLAUDE.md](CLAUDE.md).

## Secrets

git-crypt, one key. Encrypted paths are declared in [.gitattributes](.gitattributes)
(`secrets/`, `private/`, `machines/*/recovery.yaml`) and [koseki/.gitattributes](domains/forge/koseki/.gitattributes).
sops recipients per host: [.sops.yaml](.sops.yaml). After cloning:

```sh
git-crypt unlock
git config core.hooksPath platform/scripts/hooks   # pre-commit refuses git-crypt files in clear
```

No CI for now.
