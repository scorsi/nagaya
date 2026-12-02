# ADR 0009 — CI and cache with kajiba and oroshi

Status: Accepted — 2026-12-02

## Context

kajiba is the homelab's forge and CI; oroshi its package registry, Nix binary cache first. A
result built once should never be built again by another machine, an agent or the CI, and a
laptop should be able to hand heavy targets to the CI's runners instead of building them.

## Decision

- **oroshi is dandori's shared cache.** Every machine and runner substitutes from it; trusted
  builders (the CI's runners, the owner's machines) push to it every target they build. A test
  target's output being the proof it passed (0004), a test that passed anywhere is not rerun
  anywhere else. Pushes are signed with oroshi's keys; consumers only trust those.
- **kajiba runs dandori.** A push to nagaya runs `dandori test` on the change's affected targets
  (0005) against the merge base, on kajiba's runners. One repository, many products: the CI
  reports per target, and kajiba's per-repository settings (today `ci = "push"` per former
  repository) become one nagaya pipeline.
- **Remote execution from a laptop.** `dandori test --remote` evaluates locally, then submits the
  derivations still missing from oroshi to kajiba's runners instead of building them; the results
  land in oroshi and the laptop substitutes them. The protocol is kajiba's, through its CLI and
  API; dandori adds no remote-execution protocol of its own.
- Large CI work is split by dandori (per target, bounded evaluation, 0006), never by one
  `nix flake check` of the repository.

## Consequences

- The homelab being off is not a blocker: dandori works locally with the local store alone;
  oroshi and kajiba add sharing and offloading when they are up.
- kajiba needs a nagaya-aware pipeline and a submission API for remote targets; oroshi needs
  push access for trusted builders. Both are tracked in their products when this ADR is
  implemented.
