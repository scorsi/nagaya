# genkan

Reverse proxy in Go for a Nix homelab. Read `docs/adr/README.md` and
`docs/milestones.md` before proposing anything.

## Working rules

- Discussion happens in French; everything committed to the repo is in
  English.
- Design phase: the user writes the core code. Claude produces ADRs, docs,
  and later tests, boilerplate and refactoring when asked. No implementation
  code unless the user asks for it.
- Every structural decision gets an ADR (`docs/adr/NNNN-kebab-title.md`,
  sections: Context, Decision, Alternatives considered, Consequences, Status)
  and a row in `docs/adr/README.md`. Accepted ADRs are not rewritten; a new
  ADR supersedes them.
- Nothing enters the scope without the user's agreement. Present options with
  trade-offs and a recommendation; the user decides.
- Questions that belong to kekkai (overlay network) or Torii (public VPS, a
  a platform host) are flagged, not decided here.
- Verify from the monorepo's root with `dandori test //domains/network/genkan/...`: the Go
  packages' tests and fmt, nixfmt over `nix/`, and the system tests of `tests/` (Lua scripts over
  nspawn containers). Their Python predecessors in `nix/` (`vm-test`, `vm-test-edge`) remain
  checks of the root flake until they are removed. Format with `dandori fmt` (`--check` to verify).

## Hard constraints

- No Tailscale integration. Tailscale is a transitional provider of an
  overlay address and of certificate files only.
- Secrets in config are sops file paths, never values.
- Dependencies: only those listed in ADR 0005; anything else needs an ADR.
- Nix flake is mandatory: package (`buildGoModule`), NixOS module, devShell,
  checks (`genkan-*` in the monorepo's root flake, built one at a time from the root). Unit
  tests run on every system; the NixOS VM test needs a Linux builder.

## Vocabulary

- The platform: the homelab's Nix configuration. Hosts: `jiban` (nix-darwin), `ishizue`
  (NixOS VM, runs genkan), Torii (future public VPS, runs genkan in
  passthrough role), later mini-PCs and a NAS.
- kekkai: the future overlay network replacing Tailscale; provides stable
  per-node addresses and transport encryption.
- kajiba: a future git forge; may need path-prefix routing.
- Go packages take plain English names (`config`, `router`, `cert`, `logging`, `metrics`);
  Japanese names are for repos and hosts only.
