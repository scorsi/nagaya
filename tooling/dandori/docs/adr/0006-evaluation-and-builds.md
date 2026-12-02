# ADR 0006 — Evaluation and builds

Status: Accepted — 2026-12-02

## Context

Evaluating many NixOS tests in one `nix` process needs more than 12 GB and has OOM-killed the
laptop; evaluating 187 checks one `nix eval` each took most of a verification run; results built
with `--no-link` were deleted by the nightly garbage collection.

## Decision

- dandori evaluates only the targets to build (0005), with **`nix-eval-jobs`**: parallel workers,
  a memory cap per worker (`--max-memory-size`), and each derivation's cache status, so cached
  targets are skipped without building or substituting anything.
- It builds the rest with `nix build`, in a memory-capped scope where systemd is available,
  with a timeout per target, and reports per target: cached, built, failed (with the log's
  failing lines), timed out.
- Results are kept under GC roots in `dandori-out/roots/`, and pushed to **oroshi** when a cache
  is configured, so other machines and agents substitute them.
- A target hanging past its timeout is killed and reported, never waited on silently.

## Consequences

- Verifying a change costs the evaluation of its affected targets plus their builds; an
  unaffected repository costs reading BUILD files.
- dandori depends on `nix-eval-jobs` (from nixpkgs, through the root flake).
