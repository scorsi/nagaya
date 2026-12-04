# ADR 0011 — Pilot measurements

Status: Measured — step 1 on 2026-12-03, step 3 on 2026-12-03, again for step 4 on 2026-12-04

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

kekkai's 16 checks as dandori targets (`50c31f60`): its crates (`rust_test`, clippy `-lint`),
its 9 system tests (8 nspawn, `reload` in a VM), `relay-has-no-tunnel` and `modules-eval`
(`nix_test`), `buf-lint` and `versions-identical` (`sh_test`), and a `-fmt` per target in place
of treefmt: 92 test and lint targets under `//dandori/...` and `//kekkai/...`. The log and metric
validation (nisshi, masu) of four VM tests was ported right after the measurement, the `nisshi`
and `masu` binaries as `rust_binary` targets; then kekkai's root flake checks were deleted (ADR
0012).

Same laptop, same protocol as step 1: a worktree, every output in the store at the start, each
scenario a commit on top of the previous one. Two runs per scenario: `dandori test` (the
targets affected against `main`, the daily use), then `dandori test --all` (every target
evaluated, dandori's and kekkai's, the counterpart of step 1's 16 builds).
The second run finds the first's builds in the store: it measures the evaluation.

| Scenario | `dandori test` | `dandori test --all` | Step 1 |
|---|---|---|---|
| (c) no change, same commit | 0.15 s, nothing affected | 37 s, 92 cached | 2.4 s |
| a new commit changing nothing kekkai uses | 0.04 s, nothing affected | 37 s, 92 cached | 92 s |
| (b) a line in `kekkai/README.md` | 0.03 s, nothing affected | 37 s, 92 cached | 94 s, 1 check |
| a comment in another product | 0.04 s, nothing affected | 37 s, 92 cached | 97 s |
| (a) a comment in `kekkai-lighthouse/src/main.rs` | 470 s, 21 affected, 10 built | 34 s, 92 cached | 913 s, 14 checks |

The one-crate edit built the lighthouse crate's `-fmt`, `-lint`, test and test lint, then what
runs its binary: `modules-eval` and the five system tests with a lighthouse (`nat-direct`,
`nat-relayed`, `relay-upgrade`, `reload`, `roaming`). The 11 cached ones are those tests' `-fmt`
and `-lint`: they depend on the crate in the graph but read only their `files` deps, so their
derivations did not change. The other four system tests and every crate but the lighthouse's
were not affected.

Reading:

- **Nothing to do costs nothing**: affected targets are computed from the BUILD files without
  evaluating Nix, so a commit that leaves kekkai alone answers in milliseconds, against 92 s.
- **Evaluating every target costs about 35 s**, once, in one `nix-eval-jobs`: step 1 paid
  2 to 11 s per check, 95 s in all.
- **A leaf crate's edit rebuilds what uses that crate**: 10 targets in 7.8 minutes instead of 14
  checks in 15 minutes; the remaining time is the five system tests, which do run the changed
  binary.

### Again for step 4, 2026-12-04: validators, protos, masu and nisshi

Re-measured for ADR 0008's decision point at `0c91224f`, same laptop and protocol: kekkai's log
and metric validation ported, its protos generated by `proto_library` (prost and tonic 0.14),
and masu and nisshi migrated too, 179 test and lint targets in all.

| Scenario | `dandori test` | `dandori test --all` | Step 1 |
|---|---|---|---|
| (c) no change, same commit | 0.15 s, nothing affected | 52 s, 179 cached | 2.4 s |
| a new commit changing nothing kekkai uses | 0.04 s, nothing affected | 52 s, 179 cached | 92 s |
| (b) a line in `kekkai/README.md` | 0.04 s, nothing affected | 52 s, 179 cached | 94 s, 1 check |
| a comment in another product (genkan) | 0.04 s, nothing affected | 52 s, 179 cached | 97 s |
| (a) a comment in `kekkai-lighthouse/src/main.rs` | 481 s, 21 affected, 10 built | 49 s, 179 cached | 913 s, 14 checks |

The same 10 targets as at step 3 build after the crate edit, now with the log and metric
validators in the system tests: the time is unchanged (481 s against 470 s). Evaluating every
target grows with their number, about 50 s for 179 against 37 s for 92, still once per run in
one `nix-eval-jobs`, where step 1 paid 95 s for kekkai's 16 checks alone.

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
