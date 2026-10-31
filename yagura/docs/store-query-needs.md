# What yagura needs from the stores

Input for the design of masu-query and nisshi-query (and the status endpoints of masu-store
and nisshi-store). Needs, not an API: each store's ADRs decide the shape.

## Common to both

- Identity `reader` (token now, mTLS later) allowed on status and queries.
- A time range `[from, to)` on every query; RFC 3339 timestamps.
- Bounds on range, points and response bytes; past them, a 4xx with a reason the UI can show.
- Pagination by an opaque cursor; results sorted by `ts`.
- JSON (or NDJSON for record streams), documented schemas.
- First implementation may scan the stores' files; an engine can replace it later behind the
  same API.

## Status (stores)

What `GET /v1/status` already gives is enough for the first screen: per node and stream the
last receive time and newest `ts`, the last agent status (spool, paused), free disk.

## nisshi-query

- Records filtered by `node`, `service`, `event`, `level`, time range; `limit` + cursor.
- Histogram: record counts per time bucket, split by `level`, same filters (log volume strip,
  correlation with metrics).
- "Live" view = polling with the cursor; no streaming needed.

## masu-query

- Latest value of given series for a node and service (e.g.
  `azukari_last_snapshot_timestamp_seconds`): the cheapest query, first needed.
- Series discovery: series names and label sets known for a node, service and name prefix,
  over a time range.
- Range query: one series (name + exact labels) over a range with a `step`; downsampling in
  the store (`last`, `avg`, `max`), and `rate` for counters with reset handling, so kenbun gets
  the same results.
- Scrape health as a series: `up` and `error` per node and service.
