# Consolidated disposable development backend

This directory is local-only infrastructure, not a hosted migration or deployment.
Supabase CLI **2.122.0**, PostgreSQL 17, Auth, PostgREST, Storage, Realtime,
Kong, Studio and local mail run in the existing **dedicated** WSL distro
`PlaySpotAcceptance20261030`, storage `D:/PlaySpotIsolated20261030/wsl`, Docker
socket `/run/playspot-docker.sock`, data-root `/var/lib/playspot-docker`.
Docker Desktop and its disks are never started, attached or changed.

## Start and stop

From the Mobile repository, with the dedicated daemon already running:

```powershell
npm ci --prefix supabase/tests/runtime
./tooling/dev-stack/start.ps1 -DashboardRoot PATH_TO_DASHBOARD -Initialize
```

Use `-Initialize` **once on an empty new application database only**. It refuses
an existing application or Auth users; it never resets/replays the database.
On subsequent starts omit that switch. Run `verify.ps1` independently.
`stop.ps1` stops only containers belonging to this project; it keeps all volumes.
The existing acceptance project on 56621 remains separate and untouched.

API 56821, PostgreSQL 56822, Studio 56823, local mail 56824 are loopback only.
All nine core containers and the optional single Edge container must each have
exactly one dedicated **internal** Docker network.
Actual guest and Windows listeners are checked, not inferred from config.
Fixed relays are necessary because this daemon does not publish ports from an
internal bridge. The relays cannot target arbitrary destinations.

Generated `.env.dev-local.json` contains only the local public client key.
Select **PlaySpot Dashboard - Consolidated dev (Chrome)** or
**PlaySpot Mobile - Consolidated dev (Chrome)**. No hosted selection/fallback.
The native Android profile additionally needs a selected device and explicit
loopback port forwarding; browser builds do not establish device acceptance.

For a browser build that additionally blocks hosted subresources, build each
client with `flutter build web --no-web-resources-cdn --dart-define-from-file=.env.dev-local.json`.
From Mobile run:

```powershell
node tooling/local-supabase/local-web-server.mjs PATH_TO_DASHBOARD/build/web dashboard 56821
node tooling/local-supabase/local-web-server.mjs PATH_TO_MOBILE/build/web mobile 56821
```

URLs are http://127.0.0.1:51751 and http://127.0.0.1:51752. This explicit selection
sets the CSP to the new local API; it never permits hosted connections. Default
server behavior remains the original acceptance ports 51651/51652 and API 56621.

## Reproducible baseline and reference data

`manifest.json` pins a versioned **application-schema-only** checkpoint and 17
reviewed prerequisite/forward deltas. The checkpoint contains no customer rows,
credentials or managed-schema replacements. Its preserved export provenance and
one intentional local notification transport replacement are recorded there.
No private export path is required to initialize this versioned baseline.

Delta 20261101133717 hardens live-booking active-account/branch
authorization; it was tested/applied only to the preserved synthetic stack. See
docs/audits/LIVE_BOOKINGS_ACTIVE_ACTOR_20261101.md. Historical collision identities
remain unchanged; this manifest is not a hosted apply list.
The later reviewed deltas 20261101135552 / 20261101140141 align live-read fields
and extend room-assigned activity title discovery. Their local results and pending
flexible-pricing work are in docs/audits/ROOM_ACTIVITY_DISCOVERY_STAGE1_20261101.md.
Delta 20261101145645 preserves omitted room fields during authorized partial saves;
explicit equipment removal remains possible. See the canonical handover for the
local regression evidence and the still-unimplemented booking/pricing slice.

The historical migrations are **not** an empty-database migration chain: initial
core DDL is absent and timestamp 20260927000010 is duplicated. Do not replay all
files or claim hosted migration-ledger equivalence. Managed Supabase schemas and
roles come from the CLI images. Auth triggers attach only the role-fixed profile
creator before notification settings; metadata cannot choose an elevated role.

Schema exports omit reference rows. `synthetic-permissions.json` is an explicit
**local fixture** catalogue derived from client keys and server requirements,
with every global role default FALSE. The synthetic lounge owner receives a
scoped fixture template; cashier grants go through the real audited owner RPC.
This does not reconstruct or certify Production's actual permission defaults.
Synthetic passwords/server keys remain in the private runtime directory.

The journey grants each operational capability together with its known Dashboard
aliases through the owner RPC. `cashier-permissions.mjs` can independently verify
and align those synthetic grants without creating bookings or collecting money.
This preserves the client's deny-wins alias rule; granting just one alias would
incorrectly leave the intended fixture controls disabled. The refund completion
probe aligns the close alias only after the actual denied-close/owner grant check.

Scheduled jobs must be absent, SMS/external providers disabled, local mail only,
and notification delivery explicitly suppressed behind a private local marker.
Notification rows remain real; external FCM/push delivery is **not** verified.
Edge is disabled in the default automatic startup config, but an explicit local
serve was verified using Edge Runtime v1.77.8 and pinned SDK 2.49.8. See below.

## Private receipt Storage (local review change)

Fresh initialization now includes bootstrap-storage.sql after Auth bindings.
For the already-running consolidated stack only, apply-storage.mjs applies that
step atomically **only when Storage has no buckets or policies**. Existing Storage
is rejected rather than overwritten. Do not run either against a hosted database.

Current Mobile writes payment-proofs/USER_ID/BOOKING_ID/receipt.EXT after booking
creation; Dashboard requests a signed URL. The new bucket is private, max 5 MiB,
JPEG/PNG/WebP/PDF. Active owners of pending/upcoming, still-unverified (unpaid/pending) bookings can upload/upsert.
Read requires the booking customer, an active super admin, or active branch staff
with billing_checkout. Customers cannot delete proof objects; other customers and
staff upload are denied. Revoking cashier permission rejects new reads/signing
with the existing JWT. Already-issued signed URLs remain bearer capabilities until
expiry (Dashboard currently requests 600 seconds); do not claim instant revocation
of those URLs. Legacy receipts/aliases and other asset buckets are not imported.

Run storage-acceptance.mjs PRIVATE_DIRECTORY REPORT_JSON for actual Auth/API/Storage
requests, canonical receipt attachment and independent no-collection ledger checks.
It preserves synthetic state in private/storage-state.json, creates one synthetic
pending manual-transfer booking and opens a separate zero-starting-cash shift if
needed. It does not approve a deposit or attest any actual external transfer.

## Real local API journey

Run `journey.mjs PRIVATE_DIRECTORY REPORT_JSON`, then the existing shared probes
in `tooling/local-supabase`: `retry-probe.mjs`, `refund-probe.mjs`,
`reconcile-refund.mjs`, `finish-refund-journey.mjs` (same two arguments, in order).
These assert the selected loopback identity before requests. The journey creates
synthetic bookings, collections and refund attestations, ending with a closed
shift and zero-net ledger. No external cash/wallet transfer occurs.

This is authenticated API/database evidence shaped from the two client contracts.
It is not a browser cash checkout, installed-device E2E, complete Storage receipt
acceptance, Edge-runtime execution or hosted compatibility claim.

## Optional local Edge verification (no hosted keys)

The currently verified runtime is supabase_edge_runtime_playspot-dev-clean-20261031,
image public.ecr.aws/supabase/edge-runtime:v1.77.8. Its only network is the owned
internal bridge and SUPABASE_URL is http://kong:8000. Keep that isolation; do not
attach the running service to an internet-enabled network or disable JWT checks.
verify.ps1 supports exactly the nine required services plus this one validated
optional Edge service. Both nine-service and ten-service cases were executed.

Copy canonical supabase/functions into the Linux project's empty functions
directory once; preserve and compare existing files rather than overwriting them.
The command used in the dedicated distro, with private output redirection, is:

    DOCKER_HOST=unix:///run/playspot-docker.sock /opt/playspot-tools/supabase functions serve --workdir /opt/playspot-dev-clean-20261031/project --network-id playspot-dev-clean-internal-20261031

Initially the function returned 503 because the internal network prevented NPM
resolution. The required public SDK cache was prepared using the **same** image's
bundle command in a separate credential-free container. It never served/evaluated
the handler. Tested preparation configuration:

- container playspot-edge-cache-prep-20261031, now stopped and preserved;
- network bridge for public dependency fetching only; no application network or keys;
- read-only root and /sources bind to the local canonical functions, all capabilities
  dropped, no-new-privileges, 512 MiB memory, 128 PIDs, 64 MiB tmpfs /tmp;
- volume supabase_edge_runtime_playspot-dev-clean-20261031 at /root/.cache/deno,
  DENO_DIR set to that path;
- entrypoint edge-runtime, arguments: bundle --entrypoint
  /sources/create-lounge-staff/index.ts --output /tmp/staff.eszip --checksum sha256
  --timeout 120. This caches the npm:@supabase/supabase-js@2.49.8 import graph.

Do not bypass isolation to make a service fetch dependencies. Cache is local
runtime storage, not a checked-in credential/artifact. OCI digest, network and
credential-free preparation evidence are in the consolidation audit evidence.

Run edge-acceptance.mjs PRIVATE_DIRECTORY REPORT_JSON: seven actual Deno/Auth/API
authorization groups passed. A controlled Edge stop/start and provisioning replay
returned the same staff user, with exactly one Auth account. The original 87 Node
tests remain a different evidence level. No external FCM/geocoding delivery or
destructive handler execution is claimed. Source functions were unchanged.


## Activity pricing continuation — 2 November

The preserved stack already has five locally reviewed activity changes. Do not
replay them or reset this database. On a separately marked fresh copy of the same
reviewed application baseline, inspect dependencies and apply only these changes
in order: 20261101150330 rate configuration, 20261101154501 canonical quotation/
booking snapshots, 20261101160145 read catalogue, 20261101231853 discovery starting
prices, 20261101231957 verified-deposit session guard. Source preimage assertions
must pass; stop on mismatch, do not repair history or modify historical migrations.
The local baseline procedure does not prove compatibility with a hosted database.

For existing-stack regressions set PLAYSPOT_TEST_RUNTIME to the existing pinned pg
runtime; use activity-booking-contract.mjs PRIVATE REPORT --installed-local and
activity-financial-integration.mjs PRIVATE REPORT --installed-local. Both roll back
synthetic test rows and skip schema replay. The latter now covers13 groups including
actual synthetic cash refund/replay. Reports and exact Dart client phase ordering
are in docs/audits/ACTIVITY_CLIENT_INTEGRATION_20261102.md and canonical handover.

Private activity-client-input/state/account files remain outside Git. A distinct
synthetic cashier avoids changing existing permissions after the baseline's global
user/permission uniqueness conflict. Never print private JSON or put server keys
in Flutter. Ordinary CI skips the explicitly opted-in actual local client tests.

## Reviewed feature-gate continuation — 2 November

Existing isolated database now includes, after the five activity migrations above:

1. `20261102153150_branch_scoped_staff_permission_uniqueness.sql` (retain lounge-scoped uniqueness; remove obsolete global constraint).
2. `20261102153154_activity_open_time_contract.sql` (shared canonical start/close and immutable activity snapshots).
3. `20261102162848_no_deposit_activity_settlement.sql` (explicit server postpay quote; narrow final transfer attestation).
4. `20261102170051_activity_booking_operational_fields.sql` (canonical fields in operational reads; immutable postpay agreement).
5. `20261102173103_booking_page_canonical_columns.sql` (three nonexistent paginated-read columns).

These new reviewed sources were applied only to this disposable stack with guarded
preimages and local SQL transactions, not CLI history repair. **Do not replay on
this installed database**, run db push or infer hosted compatibility. On a separately
authorized fresh copy, verify the effective baseline, apply sources in this order
with ON_ERROR_STOP, then NOTIFY pgrst,'reload schema'. Stop on any guard mismatch.

`no-deposit-activity-contract.mjs PRIVATE REPORT --installed-local` runs 31
rollback-only groups and never applies schema. The real-client phase order is:
prepare-no-deposit-client-fixture.mjs PRIVATE (new dedicated synthetic branch),
Dashboard `test/local/no_deposit_booking_local_test.dart` stage configure,
Mobile same relative test stage book, Dashboard stage settle, Mobile stage history.
Set PLAYSPOT_LOCAL_TEST_DIR and PLAYSPOT_ACTIVITY_STAGE explicitly; optional
PLAYSPOT_LOCAL_TEST_REPORT receives a sanitized JSON path. These phases use actual
client Auth/data sources and guarded loopback HTTP, not UI interaction. Never rerun
the booking phase blindly: it creates a fresh hold; preserve the private state.
`no-deposit-client-ledgers.mjs PRIVATE REPORT` independently verifies the client
booking and creates a second synthetic concurrent-transfer booking. Preserve both.

Manual final-transfer attestation is deliberately limited to a completed, explicitly
agreed no-deposit activity booking with zero prior collections. Mixed/partial or
historical transfer settlement requires reconciliation; do not route it to legacy
approval. Existing verified deposit + partial/final canonical cash remains supported.

## Discovery continuity continuation — 2 November

After the ten feature migrations above, the isolated stack now includes ONLY the
reviewed additive `20261102211000_activity_discovery_selection_context.sql`.
It adds optional server-matched IDs to discovery; client intent survives the real
lounge route into room filtering and checkout. No financial write contract changed.
Use `activity-discovery-context-contract.mjs PRIVATE REPORT --installed-local`
for rollback-only10 groups; `--review-change` is for a pre-install isolated copy,
and `--apply-reviewed-only` explicitly applies just this reviewed file once.
Never use the apply mode on this already-installed stack or hosted services.
The actual Mobile local test has a safe `PLAYSPOT_ACTIVITY_STAGE=discovery` phase:
anonymous/customer reads, selection -> quote60/deposit0, hold released, no booking
or financial write. Existing book/settle/history fixture rows remain preserved.
See ACTIVITY_DISCOVERY_CONTINUITY_20261102.md and the canonical handover.
