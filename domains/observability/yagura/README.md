# yagura (櫓)

> UI of the homelab's observability stack: node state, metrics ([masu](../masu)) and logs
> ([nisshi](../nisshi)) in one place, with views that cross signals.

*物見櫓 (monomi-yagura): the watchtower, from which the whole quarter is seen at once.*

**Status:** Y0 implemented and acceptance-tested: SvelteKit SSR UI, passkeys and store
status. The visual shell follows Kajiba's palette and full-height shell, overview, account page and collapsible
source sections and system/light/dark themes. The real-store NixOS integration test passes.

## Role

Every view of the stack: "latency rose on annai at 14:02, show the logs of that minute on that
node". The stores expose data through their query services; yagura shows it.

## Not its job

Storing (masu, nisshi), collecting (hikyaku), alerting (hansho), analysis (kenbun), querying
store files directly.

## Documents

- [ADR 0001 — scope and boundaries](docs/adr/0001-scope.md)
- [ADR 0002 — yagura owns every view](docs/adr/0002-view-ownership.md)
- [ADR 0003 — SvelteKit with SSR on Node](docs/adr/0003-sveltekit-ssr.md)
- [ADR 0004 — dependency policy](docs/adr/0004-dependency-policy.md)
- [ADR 0005 — authentication](docs/adr/0005-authentication.md)
- [ADR 0006 — workspace and packages](docs/adr/0006-workspace.md)
- [What yagura needs from the stores](docs/store-query-needs.md)
- [Milestones](docs/milestones.md)

## Conventions

Nix flake, NixOS module, `nixosTest`. Docs in English.

## Develop

Node 24 and pnpm 11.27 are provided by `nix develop .#yagura`, from the monorepo's root. Install the locked dependencies:

```sh
pnpm install --frozen-lockfile
export ORIGIN=http://localhost:5173
export YAGURA_STATE_DIRECTORY="$PWD/.local/state"
export YAGURA_MASU_URL=https://masu.example.test:9472
export YAGURA_MASU_TOKEN_FILE=/absolute/path/to/reader-token
export YAGURA_MASU_CA_FILE=/absolute/path/to/masu-ca.pem
export YAGURA_NISSHI_URL=https://nisshi.example.test:9473
export YAGURA_NISSHI_TOKEN_FILE=/absolute/path/to/reader-token
export YAGURA_NISSHI_CA_FILE=/absolute/path/to/nisshi-ca.pem
pnpm dev
```

In a second shell with the same `ORIGIN` and `YAGURA_STATE_DIRECTORY`, run:

```sh
node apps/yagura/server/cli.ts enroll
```

The command revokes all passkeys, sessions and pending ceremonies, then prints a single-use
link valid for ten minutes. Its secret is in the URL fragment and only its hash is stored.
Opening the link previews the owner and expiry without consuming it; successful passkey
registration consumes it and signs in. Further passkeys are managed from **Account** after
signing in. Removing a passkey revokes every session and pending ceremony; the last passkey
cannot be removed. Recovery is another `enroll` command on the host.

`*_URL` is the store's HTTPS origin, with no path or credentials. Tokens are read from files
only on the server. `*_CA_FILE` is optional when the store uses a system-trusted CA; TLS
certificate and hostname verification are always enabled. Store redirects are refused.
`YAGURA_SILENT_SECONDS` defaults to 600. The status page refreshes every 15 seconds.

An agent's spool and paused state are snapshots from its last accepted push, not live probes.
Each node appears once per store: silence uses its latest nonzero receive time across all
known streams, not the record timestamp. Stream IDs, acknowledgements and individual times
remain available in the node's details; the newest record time is the maximum across streams.
No streams or an unreachable store means **unknown**; a node whose streams all have receive
time zero is also unknown, for example after a restore.

## Build and run

```sh
pnpm check
pnpm test
pnpm build
HOST=127.0.0.1 PORT=9480 node apps/yagura/build/index.js
```

The production command needs the same environment as development, with `ORIGIN` set to the
public HTTPS origin. Terminate TLS at a reverse proxy and keep the Node listener on loopback.
HTTP origins are accepted only on localhost for development and browser tests. Never disable
TLS verification for a store.

The Nix package contains `yagura` (the enrollment command) and `yagura-server` (production SSR)
with its production dependencies. From the monorepo's root, `nix build .#yagura` builds and checks it; the `yagura-*` checks also
evaluates the NixOS module. A minimal service configuration, importing the flake module:

```nix
services.yagura = {
  enable = true;
  origin = "https://yagura.example.test";
  masu = {
    url = "https://masu.example.test:9472";
    tokenFile = "/run/secrets/masu-reader";
    caFile = "/etc/ssl/masu-ca.pem";
  };
  nisshi = {
    url = "https://nisshi.example.test:9473";
    tokenFile = "/run/secrets/nisshi-reader";
    caFile = "/etc/ssl/nisshi-ca.pem";
  };
};
```

The module uses a dedicated `yagura` user, `LoadCredential` for reader tokens, a loopback HTTP
listener (port 9480), and `/var/lib/yagura` for private passkey/session state. Persist that
directory on impermanent hosts. No firewall port is opened. For host enrollment:

```sh
sudo -u yagura env ORIGIN=https://yagura.example.test \
  YAGURA_STATE_DIRECTORY=/var/lib/yagura yagura enroll
```

Only the origin and state directory are needed by the CLI; it does not read the stores.

## Verification and current limits

`pnpm test` covers the file transactions across separate processes, recovery revocation,
corrupt-state refusal, status parsing and integer precision, silence and configuration checks.
`pnpm test:e2e` runs feature-oriented Playwright specs for enrollment, passkey login and
management, recovery, node-state display, and navigation/theme preferences. Each test starts fresh private state and a
production server, with a virtual authenticator and a TLS status fixture. Run `pnpm build` first and install Chromium with
`pnpm --filter @yagura/app exec playwright install chromium` (or set
`PLAYWRIGHT_BROWSERS_PATH` to an existing compatible installation). The browser test also needs
`openssl` on `PATH`; it creates its certificates and secrets in a temporary directory.

The authentication file uses a cross-process lock shared by the CLI and server. A process
killed during a transaction can leave `state.lock`; subsequent operations fail closed. Stop
yagura and any enrollment command before removing that empty lock directory, then restart.
Do not remove the lock while a writer is running. The state itself is written by temporary
file, fsync and atomic rename; malformed state is never silently replaced.

No query APIs, charts, product-specific views, PATs or mTLS are included in Y0.

The Linux `vm-node-state` check starts actual masu/nisshi stores and the packaged yagura service in
one NixOS VM. It pushes real protobuf/zstd batches, enrolls a virtual passkey through the UI,
checks receive freshness, paused/running agent snapshots and disk values, then verifies
silence after delivery stops and the UI state when nisshi is stopped. The stores are test-only
flake inputs; yagura's runtime still depends only on their HTTP contracts.

Run the VM on a Kajiba runner with KVM (new files must be staged for `--worktree`):

```sh
kajiba ci run --worktree --repo scorsi/yagura --system x86_64-linux --check vm-node-state --detach
kajiba ci watch <run-id>
```

Y0 acceptance passed on `x86_64-linux` on 2026-10-31 in Kajiba run
`01M69S5WRNB6FPCM4GS6K4P8XA` (exit 0). This real-store VM test complements the separate browser
fixture test; it does not deploy yagura.

The canonical account page is `/-/account`; existing `/passkeys` links redirect there.
The shell and account bands follow Kajiba, including the icon theme cycle. Inter and
JetBrains Mono variable font subsets are served locally from `static/fonts`, with their OFL
licenses alongside the assets. No third-party font requests are made.
