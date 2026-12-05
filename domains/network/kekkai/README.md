# kekkai (結界, "the barrier")

A small authenticated overlay network: a Noise-based tunnel between nodes, with
lighthouses for discovery and relays for hard NAT. One Rust implementation of
the protocol and its CLI. See [`docs/adr/`](docs/adr/) for the design decisions
and [`docs/milestones.md`](docs/milestones.md) for the plan.

Status: **v0.0**, skeleton only, no protocol code yet.

## Layout

- `proto/` — the control API contract (`kekkai.control.v1`), buf.
- `kekkai-core/`, `kekkai-io/`, `kekkai-control/` — Rust libraries.
- `kekkai-node/`, `kekkai-lighthouse/`, `kekkai-relay/` and `kekkai-cli/` (`kekkai`) — Rust binaries.
- `nix/` — packages, NixOS and nix-darwin modules (configuration only).
- `tests/` — the system tests (Lua over NixOS machines) and the other product tests, one
  directory each (root ADR 0002); `kekkai-fuzz/` — the fuzz targets and corpus (0020).
- `docs/` — ADRs, the milestone plan, the protocol specification (`docs/spec/`, with test
  vectors) and the threat model.

## Building

From the root of the monorepo, whose flake exports kekkai's outputs (`kekkai-*`):

```sh
nix develop .#kekkai                             # Rust, buf, protoc, cargo-fuzz, nushell
dandori test //domains/network/kekkai/...                        # every check: dandori targets (system tests: Linux only)
nix build .#kekkai-node .#kekkai-lighthouse .#kekkai-relay .#kekkai
```

## License

Apache-2.0, see [`LICENSE`](LICENSE).
