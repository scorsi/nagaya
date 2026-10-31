# ADR 0003 — SvelteKit with server-side rendering on Node

Status: Accepted — 2026-10-30

## Context

yagura needs a server part: the stores' credentials never reach the browser, several sources
are aggregated, sessions are checked. The house UI stack is SvelteKit, Svelte 5, Tailwind 4,
Vite and TypeScript (kajiba ADR 0006). kajiba rejected SSR because it already has a Rust server
and SSR would add a second service; yagura has no other server. yagura calls the stores over
the network, so it does not have to run on the stores' host.

## Decision

- **SvelteKit with `adapter-node`**: one Node process serves the pages, runs the server
  `load` functions and form actions, and calls the stores. TypeScript everywhere, Svelte 5,
  Tailwind 4, Vite, pnpm.
- Calls to the stores happen **only on the server** (`+page.server.ts`, `+server.ts`, hooks);
  the browser talks to yagura only.
- Charts and interactive views render in the browser from data the server loaded.
- Built by a Nix derivation (`fetchPnpmDeps`), run by a NixOS module; Node from nixpkgs.

## Consequences

- One language and one process for yagura; no intermediate API to design and type twice.
- A Node runtime on the host (tens of MB idle); acceptable since yagura need not share a host
  with the stores.
- npm dependencies run on the server that holds the stores' credentials: the dependency
  policy (ADR 0004) is part of the security model.
- SvelteKit's origin check on form actions applies; session handling is in ADR 0005.

## Rejected alternatives

- **Static SvelteKit embedded in a Rust server** (kajiba's model): a second language and an
  API between front and back to maintain for no gain here.
- **Static front with the stores called from the browser**: puts the stores' credentials in
  the browser.
