# Contributing

A personal project developed in the open. External contributions are not accepted yet;
issues and discussion are welcome.

## Development environment

`nix develop .#kekkai`, from the monorepo's root, provides Rust, buf, protoc, cargo-fuzz and
nushell. No other toolchain is supported.

## Checks

```sh
# from the monorepo's root: dandori targets (dandori/README.md)
dandori test                  # the targets a change affects
dandori test //domains/network/kekkai/...     # all of them: crate tests, clippy (-lint), rustfmt and nixfmt (-fmt), system tests
```

## Protobuf

After editing a `.proto` file: `cd proto && buf lint`, then `dandori gen` from the monorepo's
root: it generates the Rust code (server and client, dandori's `//domains/network/kekkai/proto:proto-rust`) and
links it into `proto/dandori-out/`, where kekkai-control includes it; nothing generated is
committed (ADR 0029, amendment 2026-12-03). A
new field or enum value needs a `status --json` fixture under `kekkai-cli/testdata/status/`,
written by hand (ADR 0033).

## Versioning

One semver version in `VERSION`, mirrored in every crate's `Cargo.toml` (`version`, kekkai
being a member of the repository's Cargo workspace) and printed by every binary. The
`//domains/network/kekkai/tests/versions` target fails on drift (ADR 0024).
