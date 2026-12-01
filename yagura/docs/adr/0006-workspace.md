# ADR 0006 — Workspace and packages

Status: Accepted — 2026-10-30

## Context

yagura holds the views of every product (ADR 0002) and talks to several data sources. Two
kinds of code exist: clients for the services that have a query API (masu-query, nisshi-query,
maybe hanshou and kenbun later), and views of a monitored product (kekkai, annai, genkan,
azukari…), whose data come from those sources. Source clients run on the server only (ADR
0003, 0005); views run in the browser.

## Decision

A pnpm workspace:

| Package | Holds | Runs |
|---|---|---|
| `apps/yagura` | routes, auth, node-state screen, cross-signal views | server and browser |
| `@yagura/ui` | shared primitives: theme, layout, time-range picker, empty and error states | browser |
| `@yagura/<source>-query` (`masu-query`, `nisshi-query`, later others) | typed client of one service's API: requests, response types, errors | server only |
| `@yagura/<product>-components` (`kekkai-components`, …) | the views of one monitored product, and the loader functions that fetch their data through the `-query` packages | loaders on the server, components in the browser |

Rules:

- A component never fetches; it receives data from a loader called by the app's server code.
- A `-query` package holds no credentials: the app passes them in.
- A `-components` package depends on `@yagura/ui` and on `-query` packages, never on another
  `-components` package.
- A package is created when its first view or client is written, not before.

## Consequences

- A product's views move together in one package; a new source is one new `-query` package.
- Cross-product views (correlation) live in the app.
