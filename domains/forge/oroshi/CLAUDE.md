# oroshi — notes for AI assistants

Read [`docs/adr/`](docs/adr/README.md) before making an architectural choice.
[`docs/milestones.md`](docs/milestones.md) is the plan: its acceptance criteria
are the definition of done for a milestone.

## Conventions

- Direct dependencies are limited to ADR 0002; any other crate needs a new ADR.
  Every crate forbids unsafe code.
- The workspace has one version in the root `Cargo.toml`; every member inherits
  it. `oroshi-server --version` and the `//domains/forge/oroshi/tests/versions` target enforce it (0013).
- Protocol logic lives in `oroshi-store/` and `oroshi-nix/`, HTTP plumbing in `oroshi-server/` (0003).
- Format with `dandori fmt` (`--check` to verify), checked by dandori's `-fmt` targets.
- Verify from the monorepo's root with `dandori test //domains/forge/oroshi/...`: crate tests, clippy (`-lint`),
  rustfmt and nixfmt (`-fmt`), the module checks (`tests/modules-eval`) and the system tests
  (`tests/<test>/`, VMs where a test needs its own Nix store or clock); report targets that could
  not run. `cargo test --workspace` stays the local edit loop.
- Code, comments, docs and messages are in English. Use `example.org` and
  "the deployment repository" instead of real deployment values.
