# ADR 0011 — Pilot measurements

Status: In progress — step 1 measured 2026-12-03, step 3 partly (crate tests only)

## Context

ADR 0008 measures kekkai's checks before the pilot (step 1) and after it (step 3); the owner
decides from the numbers whether dandori continues as designed (step 4).

## Step 1: baseline, the root flake's checks

Laptop: 12 cores, 15 GB. Each of kekkai's 16 checks built by its own `nix build` from the root
flake, in a scope capped at 8 GB (`--max-jobs 2 --cores 6`, one hour timeout), in a worktree of
`main` at `d43a73b2`, every output already in the store at the start. Each scenario is a commit
on top of the previous one, then the 16 builds; times are wall clock, evaluation included.

| Scenario | Time | Checks rebuilt | Derivations built |
|---|---|---|---|
| (c) no change, same commit | 2.4 s | 0/16 | 0 |
| a new commit changing nothing kekkai uses | 92 s | 0/16 | 0 |
| (b) a line in `kekkai/README.md` | 94 s | 1/16 (`treefmt`) | 1 |
| a comment in another product (`genkan/internal/config/config.go`) | 97 s | 0/16 | 0 |
| (a) a comment in one crate (`kekkai-lighthouse/src/main.rs`) | 913 s | 14/16 | 515 |

The one-crate edit, per check (in build order; the first to need the workspace's package
builds it):

| Check | Time (s) | Derivations built |
|---|---|---|
| buf-lint | 2.5 | 0 |
| cargo-clippy | 7.2 | 1 |
| cargo-test | 45.4 | 1 |
| certificates | 124.3 | 50 |
| firewall | 64.1 | 72 |
| modules-eval | 43.5 | 10 |
| nat-direct | 234.6 | 90 |
| nat-relayed | 75.5 | 54 |
| nixos-node-version | 16.0 | 20 |
| relay-has-no-tunnel | 3.4 | 1 |
| relay-upgrade | 73.2 | 13 |
| reload | 78.0 | 109 |
| roaming | 93.7 | 53 |
| treefmt | 3.3 | 1 |
| two-nodes | 45.9 | 40 |
| versions-identical | 2.3 | 0 |

Reading:

- Sources are no longer the problem ADR 0001 describes: a README, another product or an empty
  commit rebuild nothing (the `treefmt` rebuild is legitimate, it formats the README).
- **Evaluation costs about 95 s per commit** even when nothing is built: 2 to 11 s per check,
  one `nix` process each. Only an unchanged commit hits the evaluation cache (2.4 s).
- **One comment in a leaf crate costs 15 minutes and rebuilds 14 of 16 checks**: the
  workspace is one crane package, so every NixOS machine and every VM test depending on it
  rebuilds, whichever crates it actually uses.

## Step 3: after the pilot

To be measured with the same scenarios, through `dandori test`, once kekkai's system tests and
other checks are dandori targets.

### Interim, 2026-12-03: crate tests only

kekkai's crates are `rust_*` targets (`b1a465cb`), their tests the only test targets: not yet
comparable with step 1, whose 16 checks include NixOS VM tests, clippy and treefmt. Same
laptop, outputs in the store, `dandori test` without arguments (affected against `main`), each
edit uncommitted:

| Edit | dandori | Step 1 (16 checks) |
|---|---|---|
| none | 34 ms, nothing to run | 2.4 s, or 92 s on a new commit |
| a line in `kekkai/README.md` | 36 ms, nothing affected | 94 s |
| a comment in `kekkai-lighthouse/src/main.rs` | 12 s, `kekkai-lighthouse_test` alone | 913 s |

The crate graph is crate2nix's, features resolved per root crate: `kekkai-relay` and
`kekkai-lighthouse` share one `kekkai-io` derivation without `tun`, `kekkai-node` has its own with
it, as `relay-has-no-tunnel` requires.
