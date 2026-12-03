# ADR 0035 — kekkai-testkit, the system tests' tools

Status: Accepted — 2026-12-03

Adds a crate, as 0023 requires.

## Context

The system tests move to dandori (nagaya's build graph, its ADR 0007): NixOS machines driven by
Lua scripts, no Python. One of them, the certificates test (0034), needs a message 1 that no
node sends: a certificate that does not bind the sender's key (spec §4.2). It was forged by a
Python script reimplementing Noise IKpsk2, the TLVs and MAC1 with the `noiseprotocol` library.

## Options considered

- Keep the Python script: the tests' only Python left, and a second implementation of the
  handshake to keep in step with the spec.
- A `[[bin]]` in the fuzz crate: test-only already, but tooling in the fuzzing crate reads as
  fuzzing.
- A hidden subcommand of the `kekkai` CLI: the deployed binary would ship a forging tool.
- A test-only crate.

## Decision

- **`kekkai-testkit`** (`publish = false`) holds the tools the system tests run inside their
  machines, one `[[bin]]` each, built on `kekkai-core`'s own handshake code. It is never part
  of a deployment: no NixOS module, package or overlay entry installs it outside the tests.
- Its first tool is **`forge-init`**: `forge-init PRIVATE_KEY RESPONDER_KEY CERTIFICATE HOST
  PORT` sends one handshake_init carrying an arbitrary certificate TLV
  (`Initiator::with_certificate`) and prints `reply` (exit 0) or `silence` (exit 1) after 3 s.
- Dependencies: `kekkai-core` and `base64` (already the workspace's, 0028); anything else
  needs an amendment.

## Consequences

- A change of the handshake changes the forged message with it: the test cannot pass on an
  outdated reimplementation.
- The crate is a workspace member: `cargo test` and clippy cover it like the others.
