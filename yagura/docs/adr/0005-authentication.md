# ADR 0005 — Authentication

Status: Accepted — 2026-10-30

## Context

yagura shows every metric and log of the stack to one operator, and holds credentials to read
the stores. Two links need authentication: the browser to yagura, and yagura to the stores.
The stores accept a `reader` identity (masu ADR 0007, nisshi ADR 0008): a bearer token now,
mTLS with hanko SVIDs later.

## Decision

- **Browser → yagura: passkeys only** (WebAuthn), no passwords, as in every house service.
  One owner.
  - Enrollment: a host-local command (`yagura enroll`) prints a single-use link (short expiry,
    stored hashed, consumed atomically). The same command is the recovery path: it revokes the
    existing passkeys and sessions first. Further passkeys are added from a session.
  - Session: an opaque random id in an `HttpOnly`, `Secure`, `SameSite=Strict` cookie, absolute
    expiry; logout deletes it. Every route except the login and enrollment pages requires a
    session.
  - Passkeys and sessions are yagura's only state: a small file in its state directory,
    written through a temporary file and a rename.
- **yagura → stores: the stores' `reader` identity.** A bearer token now, read from a secret
  file and used only by server code; mTLS with a hanko SVID when the stores accept it (their
  step 2), then the token is removed. The stores' server certificate is verified (pinned until
  hanko issues it).
- yagura never forwards the browser's credentials to the stores, nor the stores' to the
  browser.

## Consequences

- Amends ADR 0001: besides caches, yagura stores its passkeys and sessions.
- yagura reads the stores with one identity; any finer split (per-view tokens) waits for a need.
- Losing every passkey means running `yagura enroll` on the host.

## Rejected alternatives

- **Network-only access** (no login, reachable only on a private network): the logs are
  sensitive enough that a device on that network should not read them.
- **Client certificates in the browser**: awkward on a phone; may be revisited with hanko.
