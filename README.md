# nagaya (長屋)

The row house: the homelab's monorepo. Every product lives in its own top-level directory, with
its full history imported from its former repository, and [sekkeizu](sekkeizu) deploys them.

## Products

| Directory | What it is |
|---|---|
| [annai](annai) | 案内, guidance — DNS server for the homelab. Zig. |
| [azukari](azukari) | 預かり, kept in custody — store for the homelab's data, starting with backups. Go. |
| [dandori](dandori) | 段取り, the preparation and ordering of the work — build graph and test runner: BUILD files in Starlark, affected targets. Go. |
| [genkan](genkan) | 玄関, the entrance — reverse proxy: hostname routing, static files, TLS, SNI passthrough. Go. |
| [hanko](hanko) | 判子, the seal — certificate service: Let's Encrypt today, SPIFFE identities later. Go. |
| [hikyaku](hikyaku) | 飛脚 — node agent of the observability stack: scrapes, logs, durable spool, push. Rust. |
| [kajiba](kajiba) | 鍛冶場, the forge — self-hosted git forge: hosting, CI, mirroring, web UI, CLI. Rust + pnpm. |
| [kanna](kanna) | 鉋, the plane — Neovim and its Lua config. |
| [kekkai](kekkai) | 結界, the barrier — small authenticated overlay network (Noise tunnels, lighthouses, relays). Rust. |
| [kiso](kiso) | 基礎, the foundation — common base for nix-darwin, NixOS and home-manager, as a flake-parts module. |
| [koseki](koseki) | 戸籍 — registry of repositories in OpenTofu. Being retired. |
| [masu](masu) | 枡 — metric store of the observability stack; owns the metric convention. Rust. |
| [nenpyo](nenpyo) | 年表 — event store of the observability stack. Design docs only, no flake yet. |
| [nisshi](nisshi) | 日誌, the logbook — log store of the observability stack; owns the log schema. Rust. |
| [nuri](nuri) | 塗り, the finishing coat — Yukiyo, the owner's colour palette. Nim. |
| [oroshi](oroshi) | 卸, wholesale — package registry, Nix binary cache first. Rust. |
| [rirekisho](rirekisho) | 履歴書, the résumé — static site (Astro + Svelte) and its PDF. |
| [sekkeizu](sekkeizu) | 設計図 — NixOS and nix-darwin config of every machine, and the infrastructure. |
| [shiori](shiori) | 栞, the bookmark — Starship-style status line for Claude Code. Nim. |
| [yagura](yagura) | 櫓 — UI of the observability stack. pnpm. |

## sekkeizu

`hosts/<host>/`, `features/<feature>/`, `hardware/`, `shared/`, `flake/` (apps and checks),
`infra/` (OpenTofu). Hosts: `jiban` (nix-darwin, Mac Mini), and NixOS `ishizue` (VM on jiban),
`torii-cdg` (Vultr, Paris), `hashira-01`, `hashira-02` (home LAN), `shosai` (laptop). See
[sekkeizu/README.md](sekkeizu/README.md).

## One flake, one lock

- The root [flake.nix](flake.nix) declares every external input once; [flake.lock](flake.lock) is
  the only lock. Each product's `flake.nix` is an input `path:./<product>` whose inputs `follow`
  the root's. Products reach each other through the root (sekkeizu's inputs are `scorsi-<product>`).
- The root re-exports `packages`, `checks`, `devShells` and `apps`, prefixed by product: a
  product's `default` becomes `<product>`, its `x` becomes `<product>-x` (names already starting
  with the product are kept); sekkeizu's are kept as they are. `nixosConfigurations`,
  `darwinConfigurations` and `formatter` come from sekkeizu.
- One Cargo/Go/pnpm workspace per product, no global one. Sharing a crate across products is a
  `path` dependency between workspaces. Go module paths stay `github.com/scorsi/<product>`.

```sh
nix eval .#packages.x86_64-linux --apply builtins.attrNames   # what can be built
nix build .#kekkai                                            # a product's default package
nix build .#checks.x86_64-linux.hikyaku-treefmt                # one check
nix develop .#kekkai                                          # a product's dev shell
nix fmt
cd kekkai && nix run ..#kekkai-fmt                            # format one product, from its directory
```

Run them from the repo root. Building many checks at once needs a lot of memory: see
[CLAUDE.md](CLAUDE.md).

## Secrets

git-crypt, one key. Encrypted paths are declared in [sekkeizu/.gitattributes](sekkeizu/.gitattributes)
(`secrets/`, `private/`, `hosts/*/recovery.yaml`) and [koseki/.gitattributes](koseki/.gitattributes).
sops recipients per host: [sekkeizu/.sops.yaml](sekkeizu/.sops.yaml). After cloning:

```sh
git-crypt unlock
git config core.hooksPath sekkeizu/scripts/hooks   # pre-commit refuses git-crypt files in clear
```

No CI for now.
