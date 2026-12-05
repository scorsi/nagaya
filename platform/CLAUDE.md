# CLAUDE.md

Guidance for Claude Code when working in this repo. See [README.md](README.md) for what the
repo is and how it's laid out.

## Conventions

- **Comments: English, why not what.** Only comment on non-obvious reasoning (a constraint, a
  workaround, a gotcha) — never restate what the code already says. User-facing runtime strings
  (`log`/`warn`/`die` messages, error output) are English too; older scripts still in French get
  translated when they are rewritten.
- **Dendritic pattern**: a feature is one file under `features/` (a directory when it has its
  own scripts, `private/` or `secrets/`) declaring
  `flake.modules.<darwin|nixos|homeManager>.<name>`. A host file (`hosts/<host>/default.nix`) just
  lists the feature names it imports. Adding a feature should never require editing an existing
  file other than the host(s) that opt into it.
- **Nix formatting**: run `nix fmt` from the repository root (aliased via `nix run .#fmt`) before
  considering Nix changes done. sekkeizu's checks keep their names in the root flake: build the
  ones a change touches one at a time (`nix build .#checks.<system>.<name>`; on macOS `darwin-jiban`)
  — never a whole `nix flake check` of the monorepo (`nix run .#check` builds only sekkeizu's, memory-capped).
- `shared/owner.nix` (and `shared/private/keys.nix` for the SSH public keys) holds real identity data for
  this specific user/machine: the values of kiso's options. Treat it as config to preserve, not a
  template to genericize.
- **Generic features are kiso's.** fish, git, ssh, tmux, Nix settings and the like live in
  `../kiso` (its own CLAUDE.md); change them there. The root flake imports both (nagaya ADR
  0003): a change applies at the next switch, no lock to update.

## Standing rules

1. **Repo boundary.** sekkeizu describes WHERE things run and HOW they are configured: hosts,
   features, services, network, secrets, infrastructure. Application code (in-house components,
   the résumé's content, editor config like kanna) lives in its own directory of the monorepo,
   exposes its outputs from the root flake (`inputs.<name>` while it is a sub-flake).
2. **Trust levels.** The publishable common base is `kiso` (public, a
   flakeModule: nix, shell, git, ssh, tmux, tooling, options `kiso.*`), developed in
   `../kiso`. Values that must not be public (endpoints, public keys) go to `private/` directories (`shared/private/`, `features/<f>/private/`),
   secrets to sops under `secrets/` ones; both are git-crypt encrypted (`.gitattributes`, README
   "Encrypted trees"), and nothing Nix reads from a `private/` directory may be a secret (it lands in the
   store). import-tree skips `private/`: each value is read only when used, wired by
   `shared/private.nix` or its feature's file, so the repository evaluates without the key but for
   the hosts. A work PC imports only kiso. Keep every generic feature movable: no reference to the homelab (host names,
   tailnet, IPs, domains, services) inside it — and nothing of the sort ever goes into kiso.
3. **Destructive tests.** First check that a recent backup exists (the host's azukari snapshots,
   README "Backups"). Leave no temporary file behind (`.bak`, copies, decrypted
   secrets). Report any operation that touched real data, even when it turned out harmless.
4. **Sources.** The owner's products are directories of this monorepo, reached through the root
   flake (nagaya ADR 0003), locked once by it. Never point an input at a remote URL (kajiba,
   GitHub) instead.
5. **Naming.** Components and repos take their names from Japanese construction: tools and
   building elements (jiban the bedrock, ishizue the foundation stone, kanna the plane, kiso the
   base…). As flake inputs, the owner's own flakes keep their plain name (`kanna`,
   `kiso`).

## kanna (the Neovim config)

Neovim and its Lua config live in their own directory and flake, `kanna` (`../kanna`), consumed
as `path:../kanna`; on jiban `~/.config/nvim` links to that directory (`kiso.reposDir`). A Neovim
change is committed **in `kanna/`**; sekkeizu picks it up at the next switch, no pin to move.

## Testing changes

There's no app to run — verification is the touched checks building (above), plus
(when touching the bootstrap, from this directory) `shellcheck scripts/bootstrap.sh` and
`nix shell nixpkgs#nim --command nim check scripts/bootstrap.nim`. Both are cheap; run them
before reporting Nix or shell changes as complete.

Under `infra/`: `tofu fmt -recursive infra` and `tofu plan` in the touched stack, from
`nix develop ..#infra` (or direnv in `infra/`). Never `tofu apply`: the owner applies.

## Git

Commits are SSH-signed via a plugged-in FIDO2 key (see kiso's `modules/home/git.nix`); signing just needs
a touch on the hardware key, no PIN. Creating commits (including signing) in this repo on behalf
of the user is fine — no need to ask first.
