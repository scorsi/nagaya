# yagura — milestones

Each milestone ends with passing tests (Playwright against a real instance, nixosTest with
test stores).

## Y0 — Skeleton and node state

- Repository, flake (pnpm workspace, `fetchPnpmDeps`), NixOS module `services.yagura`.
- Passkeys, enrollment command, sessions (ADR 0005).
- Node-state screen from masu's and nisshi's `GET /v1/status`: last receive per node and
  stream, agent spool and paused state, store free disk, store unreachable.
- **Done when**: login with a passkey; the screen shows a node going silent and an agent
  pausing, against test stores.

### Progress — 2026-10-31

The minimal SSR app, enrollment and recovery CLI, passkey management and node-state screen
are implemented. The visual shell is deliberately plain for the owner's upcoming Svelte
design. Browser acceptance exercises real WebAuthn ceremonies with Chromium's virtual
authenticator and a TLS-authenticated status fixture. Y0 is **not closed**: the NixOS VM test
against real stores remains to be implemented and run. No deployment is included.

## Y1 — Metrics (needs masu-query)

- `@yagura/masu-query`; backup freshness on the node-state screen (latest value of azukari's
  timestamps); first product views (`-components`) with charts; chart library recorded in
  ADR 0004.

## Y2 — Logs and correlation (needs nisshi-query)

- `@yagura/nisshi-query`; log explorer with histogram and polling; from a point on a chart,
  the logs of that node around that time.

## Y3 — kenbun's findings (needs kenbun)
