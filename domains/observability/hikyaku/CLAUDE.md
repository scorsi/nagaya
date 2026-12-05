# hikyaku — notes for AI assistants

Read [`docs/adr/`](docs/adr/) before making an architectural choice. [`docs/milestones.md`](docs/milestones.md)
is the plan: its acceptance criteria are the definition of done for a milestone.

## Contracts consumed, not owned

hikyaku is a client of masu (`../masu`) and nisshi (`../nisshi`), read at their repository
paths (dandori targets, the root Cargo workspace):

- their protos (`proto/masu/v1/`, `proto/nisshi/v1/`), whose Rust dandori generates
  (`//domains/observability/masu/proto:ingest-rust`, `//domains/observability/nisshi/proto:proto-rust`): run `dandori gen` before `cargo`;
- nisshi's `fixtures/logs/` and masu's `fixtures/records/`: hikyaku's validator and record
  builders must give the same verdict and the same `reason` on every line (ADR 0003, 0008).

A disagreement with a store is fixed in the store's fixtures first, then here; never by
loosening hikyaku alone. A store's contract change reaches hikyaku in the same commit, nothing
to bump.

## Conventions

- Crates limited to ADR 0002; any other crate is an ADR. No async runtime.
- Check from the monorepo's root with `dandori test //domains/observability/hikyaku/...`; format with `dandori fmt`
  (`--check` to verify). No Python in the tests (`hikyaku-testkit`).
- Public repository: no host names, domains, addresses or keys of any deployment.
- Code, comments, docs and commits in English.
