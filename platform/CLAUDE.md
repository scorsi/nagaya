# CLAUDE.md

Guidance for Claude Code when working in this directory. See [README.md](README.md) for what the
platform is and how it is laid out.

## Conventions

- **Comments: English, why not what.** Only comment on non-obvious reasoning (a constraint, a
  workaround, a gotcha) — never restate what the code already says. User-facing runtime strings
  (`log`/`warn`/`die` messages, error output) are English too; older scripts still in French get
  translated when they are rewritten.
- **Dendritic pattern**: a feature is one file under `features/` (a directory when it has its
  own scripts, `private/` or `secrets/`) declaring
  `flake.modules.<darwin|nixos|homeManager>.<name>`. A host file (`machines/<host>/default.nix`)
  just lists the feature names it imports. Adding a feature should never require editing an
  existing file other than the host(s) that opt into it. The options the features declare are
  under `platform.*` (`shared/options.nix` holds the base ones).
- **Nix formatting**: run `nix fmt` from the repository root (aliased via `nix run .#fmt`) before
  considering Nix changes done. The platform's checks keep their names in the root flake: build the
  ones a change touches one at a time (`nix build .#checks.<system>.<name>`; on macOS `darwin-jiban`)
  — never a whole `nix flake check` of the monorepo (`nix run .#check` builds only the platform's, memory-capped).
- `shared/owner.nix` (and `shared/private/keys.nix` for the SSH public keys) holds real identity data for
  this specific user/machine: the values of the platform's options. Treat it as config to preserve, not a
  template to genericize.
- **Two kinds of features, one directory.** A feature that is not about the homelab (the shell,
  git, ssh, tmux, Nix settings, `nix fmt` and the like) names no host, domain, tailnet, address
  or identity of it, not even in a comment: it must stay usable as it is on a machine outside
  the homelab. Those of the homelab (its services, the products it runs) read `platform.*` for
  every value.

## Standing rules

1. **Repo boundary.** The platform describes WHERE things run and HOW they are configured: hosts,
   features, services, network, secrets, infrastructure. Application code (in-house components,
   the résumé's content, editor config like kanna) lives in its own directory of the monorepo,
   under `domains/`, `libraries/` or `tooling/`, and exposes its outputs from the root flake
   (nagaya ADR 0003).
2. **Trust levels.** Values that must not be public (endpoints, public keys) go to `private/` directories (`shared/private/`, `features/<f>/private/`),
   secrets to sops under `secrets/` ones; both are git-crypt encrypted (the root `.gitattributes`, README
   "Encrypted trees"), and nothing Nix reads from a `private/` directory may be a secret (it lands in the
   store). import-tree skips `private/`: each value is read only when used, wired by
   `shared/private.nix` or its feature's file, so the repository evaluates without the key but for
   the hosts.
3. **Destructive tests.** First check that a recent backup exists (the host's azukari snapshots,
   README "Backups"). Leave no temporary file behind (`.bak`, copies, decrypted
   secrets). Report any operation that touched real data, even when it turned out harmless.
4. **Sources.** The owner's products are directories of this monorepo, reached through the root
   flake (nagaya ADR 0003), locked once by it. Never point an input at a remote URL (kajiba,
   GitHub) instead.
5. **Naming.** Components and repos take their names from Japanese construction: tools and
   building elements (jiban the bedrock, ishizue the foundation stone, kanna the plane…). A
   product keeps its plain name as the scope of its commits (`feat(kanna): …`).

## kanna (the Neovim config)

Neovim and its Lua config live in their own directory of the monorepo, `tooling/kanna`
(`../tooling/kanna`); with the `kanna-dev` feature, `~/.config/nvim` links to that directory
in the repository's clone (`platform.configDir`).
A Neovim change is committed **in `tooling/kanna/`**; the platform picks it up at the next
switch, no pin to move.

## Testing changes

There's no app to run — verification is the touched checks building (above), plus
(when touching the bootstrap, from this directory) `shellcheck scripts/bootstrap.sh` and
`nix shell nixpkgs#nim --command nim check scripts/bootstrap.nim`. Both are cheap; run them
before reporting Nix or shell changes as complete.

Under `infra/`: `tofu fmt -recursive infra` and `tofu plan` in the touched stack, from
`nix develop ../..#infra` (or direnv in `infra/`). Never `tofu apply`: the owner applies.

## Git

Commits are SSH-signed via a plugged-in FIDO2 key (see `features/git.nix`); signing just needs
a touch on the hardware key, no PIN. Creating commits (including signing) in this repo on behalf
of the user is fine — no need to ask first. The pre-commit hook lives in `scripts/hooks/`
(`git config core.hooksPath platform/scripts/hooks`).
