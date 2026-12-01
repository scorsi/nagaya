# ADR 0004 — Dependency policy

Status: Accepted — 2026-10-30

## Context

yagura's npm dependencies run server-side, next to the stores' credentials, and see every
log line read through yagura (ADR 0003). Too many dependencies widen the supply chain; too few
means reinventing well-solved problems (WebAuthn, charts).

## Decision

- **Every direct dependency is recorded** in this ADR's register (package, workspace package
  using it, reason); a milestone that adds one amends the register. Promoting a package that is
  already transitive is recorded too but needs no separate approval.
- A dependency is accepted when it solves a problem that is hard or security-sensitive to get
  right (WebAuthn, chart rendering, the framework itself); a few lines of code are written
  rather than added as a dependency.
- Prefer packages with no or few runtime dependencies of their own; runtime dependencies are
  reviewed more strictly than build-time ones.
- Versions pinned by `pnpm-lock.yaml`; the Nix build uses only the locked set
  (`fetchPnpmDeps`).

## Initial register

| Package | Used by | Why |
|---|---|---|
| `@sveltejs/kit`, `@sveltejs/adapter-node`, `svelte`, `@sveltejs/vite-plugin-svelte`, `vite` | app | framework (ADR 0003) |
| `typescript`, `svelte-check`, `@types/node` | app (build) | types, including Node server APIs |
| `tailwindcss`, `@tailwindcss/vite` | `@yagura/ui`, app (build) | styles, as kajiba |
| `@simplewebauthn/server`, `@simplewebauthn/browser` | app | passkeys (ADR 0005) |

| `@playwright/test` | app (tests) | Chromium virtual-authenticator acceptance tests against production SSR |

A chart library is chosen with the first metric views (milestone Y1) and added here then.

## Consequences

- The dependency set is reviewable in one place, and its reasons outlive the commits.

## Bundled visual assets — 2026-11-01

The Kajiba Inter and JetBrains Mono variable latin WOFF2 subsets are copied into
`apps/yagura/static/fonts` with their OFL-1.1 licenses. They are served locally,
without additional npm dependencies or third-party requests. The shell icons and
band strip follow Kajiba’s existing components.
