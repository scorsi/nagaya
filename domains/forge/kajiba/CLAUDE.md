# kajiba — notes for AI assistants

Read [`docs/adr/`](docs/adr/) before making an architectural choice; each ADR
states what was decided and why. [`docs/milestones.md`](docs/milestones.md)
is the plan — acceptance criteria there are the definition of done for a
milestone, not a suggestion. [`docs/schema.md`](docs/schema.md) is the
relational schema.

## Conventions

- The docs describe the product only: no host name, domain or value of a
  particular deployment. Use `example.org` and "the deployment repository".
- One version (`VERSION` at kajiba's root) across the Cargo workspace and
  `ui`'s `package.json`; Nix packages read `VERSION`. The
  `kajiba-versions-identical` check enforces it (0023).
- Everything kajiba ships is Rust, except the UI (TypeScript). The CLI is the
  `kajiba-cli` crate, binary `kajiba` (0007); the host binaries are
  `kajiba-server` in `kajiba-server/` and `kajiba-git` in `kajiba-git/`
  (0002, 0054), each with its own host-local subcommands.
- `proto/` is the only place `.proto` contracts are defined. Regenerate after
  editing: `cd proto && buf generate` (TypeScript; needs
  `kajiba-ui/node_modules/.bin` on `PATH`, provided by `nix develop ..#kajiba`
  run from this directory). The Rust
  code (server and client) is generated at `cargo build` time by
  `kajiba-proto/build.rs` (tonic-build), not through `buf`. Generated
  TypeScript is committed and checked fresh; generated Rust is not committed.
- Crate and module names are fixed by ADR 0002/0018/0054: `kajiba-core`,
  `kajiba-gitstore`, `kajiba-proto`, `kajiba-exec`, `kajiba-server`, `kajiba-git`,
  `kajiba-runner`, `kajiba-cli`, `kajiba-ui`. NixOS options
  `services.kajiba-server` / `services.kajiba-git` / `services.kajiba-runner`;
  system users and groups are `kajiba-server`, `kajiba-git` and `kajiba-runner`
  (0015, 0054). Don't introduce new top-level crates without an ADR.
- Logs are nisshi schema v1 lines on stderr, metrics follow masu's
  convention on a loopback listener (0022); never log a secret.
- Format with `nix run ..#kajiba-fmt` from this directory (treefmt: rustfmt,
  prettier, nixfmt), checked by `kajiba-treefmt`. Generated
  code and lockfiles are excluded.
- Every milestone's acceptance criteria are proven by kajiba's checks
  (`nix build .#checks.<system>.kajiba-<name>` from the repository root:
  unit + `nixosTest` integration) or, from J4, the Playwright `e2e` job. If
  a change can't be verified that way, say so instead of claiming it works.
