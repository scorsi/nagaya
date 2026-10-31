# ADR 0002 — yagura owns every view

Status: Accepted — 2026-10-30

## Context

Reading the observability stack today means reading the stores' files (`nisshi read`,
`masu read`) or `curl …/v1/status | jq`. The owner wants a UI to see anomalies. ADR 0001 left
open whether each component carries its own UI or yagura holds them all. Some components have
no web server at all (hikyaku only exposes a loopback `/metrics`).

## Decision

- **yagura holds every view** of the stack: node state, metrics, logs, later kenbun's
  findings. Other components expose **data** (a query endpoint with a documented schema), never
  UI components.
- **Scope today: masu and nisshi only.** Whether hanshou's front (Web Push) becomes part of
  yagura is not decided here.
- yagura answers cross-signal questions in its views (click a peak, see the logs of that node
  at that time) by calling each store's API; it has no query language of its own, only the
  structured APIs of the stores.

## Consequences

- No web server, CSP or UI release coupling added to the products; a product change that
  needs a new view is a change in yagura.
- The heavy work (filtering, downsampling, rates) stays in the stores' query services
  (masu-query, nisshi-query); yagura only shapes results for display. The needs are listed in
  [store-query-needs.md](../store-query-needs.md).
- yagura becomes the place where all signals are read, so it is a sensitive service (DNS
  query logs reveal the owner's activity): authentication in ADR 0005.

## Rejected alternatives

- **A UI per product**: one web server and one UI per product, including those that have none
  today; correlation across signals would need a second UI anyway.
- **Micro-frontends** (each product serves web components that yagura loads): version
  coupling between products and yagura, CSP across origins, and a web server per product, for
  no gain with a single operator.
