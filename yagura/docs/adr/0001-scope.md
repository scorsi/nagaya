# ADR 0001 — Scope and boundaries

Status: Accepted — 2026-10-19 (revised 2026-10-30: open questions decided in 0002–0006)

## Context

The observability base stores metrics in masu (raw scrape archive, a time-series engine
later) and logs in nisshi (hash-chained NDJSON). Each store answers questions about its own
signal. yagura was first imagined as metrics scraping, TSDB and dashboards; scraping moved to
hikyaku and storage to masu.

## Decision

- yagura is the UI of the observability stack: it holds every view (ADR 0002).
- It stores no signal data: it reads masu and nisshi through their query services
  (masu-query, nisshi-query) and their status endpoints, never their files. Its own state is
  caches, passkeys and sessions (ADR 0005).
- Its core is the view that crosses signals and nodes over a time range.
- hanshou's metric rules and kenbun's analyses use the stores' query services, not yagura.

## Decided since

- UIs: all in yagura (0002). Query language: none, the stores' structured APIs (0002).
- Stack: SvelteKit SSR on Node, TypeScript (0003); dependencies (0004); authentication
  (0005); workspace (0006).
