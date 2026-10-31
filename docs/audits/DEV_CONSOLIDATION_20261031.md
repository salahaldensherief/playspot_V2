# Dev consolidation — 31 October 2026

## Current continuation — 1 November 2026

The permanent current snapshot is now maintained in
[the existing canonical handover](../ANTIGRAVITY_FINAL_CODEX_HANDOFF.md); both AGENTS
files require reading/updating it for every task. Historical results below remain
dated evidence. Dashboard `413826ec7239ae46861db016b05a9a0b2cc5ab96` includes a54,
canonical partial/full lounge-cash refund UI, durable retries and stage-aware audit
labels; it was fast-forwarded into real local dev, NOT pushed. Mobile local dev
now includes reviewed Storage/Edge source `4e4475a0`; its canonical handover and
independent SQL verifier follow on the same local review branch.

Final new evidence: 27 focused Dashboard tests, one real local Dashboard repository
Auth/RPC journey, independent payment/movement/commission/shift/audit reconciliation,
clean analysis/format and a successful main Web build. Browser acceptance remains
incomplete; a new local server launch was rejected by automatic tool policy, with
no bypass. The preserved dedicated WSL daemon was restarted, nine existing core
services and loopback bindings verified; optional Edge is currently stopped.
Earlier 7-group Edge evidence below is historical, not a claim of current health.
Vercel current Git/environment settings remain unavailable; owner reports Production
Branch dev. No remote push/config change/hosted access/deployment was performed.
See Dashboard `docs/qa/2026-11-01-canonical-refunds.md` and its sanitized evidence.

## Latest acceptance continuation — 31 October 2026

**Delivery stopped before push:** owner authorized exactly one Dashboard dev push
of a54ad29acd58873d7f34653bacef452b308f59f7 and Preview only. Local tree/ancestry
were clean and remote remained 6113da82. GitHub metadata records the latter as
Preview, production_environment=false, deployment 7458201304. However, the owner
then explicitly reported that the **current Vercel Production Branch is dev**.
That conflicts with Preview-only effects; no push, setting change, deployment,
main change or PR merge was attempted. Resolve/verify the Vercel environment
mapping before using the single-push authorization. A Supabase token cannot
provide Vercel configuration access and was not used or persisted.

**Local-only review branch:** fix/local-storage-edge-acceptance-20261031, based
on Mobile dev 46cdfafef7b9c50774549c04636297df4ce38380. Mobile remote remains
unchanged. Dashboard still has the exact authorized source, with no new edits.

Storage ownership is canonical Mobile/Backend. Reviewed client flow:
Mobile checkout Cubit creates booking, uploadPaymentProof writes a private relative
path, attach_my_booking_receipt permits pending/upcoming owned bookings;
Dashboard manual_payment_verification_dialog signs that path for 600 seconds.
Legacy Dashboard SQL 05/46/50/63 is not a safe replay chain: policies accumulate,
05 also schedules jobs, and 50 contains public payment-proof read permission.
None of those files was replayed or modified.

A guarded local managed-Storage initializer now creates exactly one private
payment-proofs bucket and three scoped policies. **11 real Auth/PostgREST/Storage
groups passed**, including actual upload/upsert/download bytes, canonical receipt
attachment, unrelated customer/public denial, cashier upload/path forgery denial,
completed-session write denial, MIME rejection, live cashier permission revocation,
private signed download and retention against client deletion. Proof attachment
leaves payment status **unpaid**, **zero movements and zero shift entries**;
independent before/after payment rows match. No externally verified transfer was
invented. Initialization replay on existing Storage was explicitly rejected; the
stored proof remained intact and active cron jobs remain zero. A focused forward
tightening limits writes to unpaid/pending payment states as well as lifecycle;
the 11 real API groups passed again on the final policy. The specific paid-but-
upcoming financial scenario was not manufactured for this test. Final policy hash
and that limitation are in acceptance-storage-proof-freeze-20261031.json.

Evidence: evidence/dev-consolidation-20261031/acceptance-storage-bootstrap-20261031.json
and acceptance-storage-contracts-20261031.json. The baseline + 13 deltas were not
re-exported/rebuilt: this additional step was applied to verified-empty managed
Storage on the existing disposable environment. Future bootstrap includes the step;
no new full-stack clean initialization is claimed after this local review change.
No Flutter code changed and no full Flutter suites were unnecessarily rerun.

**UI blocker, newly checked:** Computer Use initialization and app discovery now
work, but get_window_state timed out twice (text then screenshot after refreshed
selection) on the returned Brave window. Stopped after the permitted recovery,
without typing credentials or taking application actions. No fresh screenshots,
UI authentication or browser financial E2E passed. Use the checklist below.

**Actual Edge Runtime acceptance:** seven real local Deno/Auth/API groups passed
on public.ecr.aws/supabase/edge-runtime:v1.77.8 using unchanged canonical functions
from dev 46cdfafe. No --no-verify-jwt flag was used. Missing JWT is rejected,
customer staff creation and privileged-role escalation are denied, venue owners
cannot provision platform owners, authorized owner staff creation succeeds, the
new cashier logs in through real GoTrue with the right branch/profile, and an
identical request recovers the same account.

The service stays on its sole internal network and targets http://kong:8000. Its
initial worker boot returned 503 due to blocked NPM resolution; that failure was
not counted as an authorization pass. SDK 2.49.8 cache preparation used the same
image in a separate credential-free, read-only-source **bundle-only** container,
then actual service requests succeeded without opening service egress. That prep
container is stopped/preserved. Image digest and verified no-credential preparation
are in acceptance-edge-isolation-20261031.json; actual assertions are in
acceptance-edge-runtime-20261031.json. FCM, geocoding, deletion handlers and hosted
compatibility remain untested.

A controlled Edge stop/start then repeated owner provisioning, retaining the
same user and exactly one Auth record. Both the nine-core and ten-with-Edge
service verifier paths passed. The verifier still requires every core service,
rejects extra identities, checks each sole internal network/loopback binding,
and checks the optional Edge SDK URL is local. The running Edge service is left
available for local testing; default config remains explicit opt-in. Startup/cache
instructions are in tooling/dev-stack/README.md. No full Flutter suites or unchanged
Node handler suites were repeated for these server-only review changes.

**Additional source gap:** Dashboard contains refunded badges but no calls to
initiate_booking_refund, execute_booking_refund or get_booking_refund_summary.
Do not invent a refund button in acceptance steps or claim that the API-only
refund implementation has a verified operator UI.

### Concise manual UI acceptance checklist (synthetic local accounts only)

1. Open Dashboard http://127.0.0.1:51751 and Mobile Web http://127.0.0.1:51752.
   Use the protected synthetic account file in D:/PlaySpotIsolated20261030/delivery/
   consolidated-dev-20261031/SYNTHETIC-LOCAL-ACCOUNTS.txt; never use hosted credentials.
2. Check owner/cashier/customer navigation and branch scope. Dashboard shows the
   existing 40 stations; forbidden staff/finance actions must stay inaccessible.
3. Customer sees the new pending manual-transfer booking and the attached synthetic
   one-pixel proof. Owner/authorized cashier can inspect the private proof; it must
   still show no verified collection. Unrelated customer must not see that booking.
4. Create a separate synthetic cash booking through Mobile. In Dashboard start and
   finish the session; finish must leave the bill due. Collect once through canonical
   checkout; record the confirmed receipt/operation identity before testing retries.
5. Check the already fully refunded API-journey booking, paid/due labels and amounts
   against its recorded zero-net receipt/movements. Refund execution UI is a source
   implementation gate; do not improvise it or attest a real transfer.
6. Check Arabic/English, station visibility, pending/stale/error states and alert
   audio after an explicit browser gesture. Record actual screenshots/results;
   HTTP 200, API success and Web builds do not satisfy this checklist.

The earlier sections below remain dated evidence, not a claim that their blocked
Storage/browser state is still current.

Current owner scope: isolated local dev only. No Production/hosted Staging access,
hosted changes, main promotion, deployment or store publication. Draft release
PRs Mobile #92 and Dashboard #88 remain unmerged. This is the current milestone
record; earlier rollout/readiness reports are dated evidence.

## Recovered and integrated source

Starting remote heads independently read with `git ls-remote`: Mobile dev
`c69bf8c0227aae2281d71cbf0ac517c58957b8a5`, Dashboard dev
`6113da82da43b8630f042b3be30e3cfeaf2560fd`. Main remains Mobile `34e0366e`,
Dashboard `7573b62b`. No hosted schema was inspected. Source migrations and the
local manifest do not establish what is applied to a hosted database.

Recovered uncommitted bootstrap/configuration work was preserved and completed.
The original dirty Mobile recovery checkout remains on its existing branch;
AGENTS and handoff hashes stayed unchanged. Existing keys, signing backup,
acceptance volumes and unsuccessful disposable attempts were retained.

Dashboard normal merge `e63e0c82` integrates existing combo calendar validity
controls from `origin/feat/canteen-combo-validity-ui-20261016`, without conflicts.
Both clients now explicitly accept the new loopback API and have named
**Consolidated dev** IDE profiles using ignored `.env.dev-local.json`.
Fail-closed hosted/key validation and financial behavior remain unchanged.

Mobile owns canonical migrations **and Edge Functions**. All Dashboard function
files were copied unchanged from `6113da82`; existing Dashboard copies remain
legacy references. Node contracts now also run in canonical Mobile CI. No Edge
deployment or Deno-runtime success is implied.

Other repairs: old stack verifier scopes its own containers when projects coexist;
shared probes explicitly allow only the two known local endpoints; local web
server selects the matching CSP/ports and still rejects hosted resources; alert
WAV header now matches existing unchanged PCM samples (2,485 samples + padding).
No new dependencies, decorative UI changes or golden updates.

## Fresh initialization and identity

One final clean initialization passed from versioned inputs in `tooling/dev-stack`:
project `playspot-dev-clean-20261031`, runtime `/opt/playspot-dev-clean-20261031`,
network `playspot-dev-clean-internal-20261031`, nine services on a dedicated
internal bridge. WSL `PlaySpotAcceptance20261030`, registry storage
`D:/PlaySpotIsolated20261030/wsl`; Docker ID
`a5425fa1-5622-4997-8e86-a80a06cec53d`, root `/var/lib/playspot-docker`.
Database image `public.ecr.aws/supabase/postgres:17.11.0.006`, actual server 17.11.
API/DB/Studio/mail bindings **127.0.0.1:56821–56824** verified in guest and host.
Original 56621–56624 stack remains running and independently verifies.

Versioned schema-only checkpoint SHA256
`f072564f9ad289e353ff86855c0c5f16981bf4d4151604e9787161b0664fd11d`
plus 13 dependency-ordered canonical deltas; see `manifest.json` for exact files,
hashes and provenance. No private schema-file path is needed to initialize it.
Managed schemas/roles come from CLI 2.122.0, not dump replacement. Effective
application inventory: 101 tables, 170 policies, real nine-argument audit logger,
zero active scheduler jobs. Reinitialization of an existing application was
explicitly rejected before writes. No reset, migration-ledger mark or blanket replay.

Missing reference rows were made explicit: local synthetic permission catalogue
has FALSE global defaults, an explicit scoped synthetic owner template and actual
audited cashier grants. It does not claim Production default-role equivalence.
Auth triggers run profile creation before settings and reject metadata-selected
super-admin elevation. Three real synthetic GoTrue accounts and 40 mixed stations
were seeded. Credentials/server keys remain private outside Git.

Startup/stop, prerequisites, client selection and probes:
[tooling/dev-stack/README.md](../../tooling/dev-stack/README.md).

## Executed acceptance matrix

| Area | Actual evidence | Remaining gate |
|---|---|---|
| Auth/roles | Three real GoTrue logins and PostgREST profile reads; metadata escalation denied | Actual application login/UI acceptance |
| Cash booking/session | Customer hold/quote/create; cashier start/complete; canonical collection receipt | Full journey through both rendered clients |
| Retry/authorization | Customer denied; revoked cashier denied with existing JWT; four concurrent identical replays; changed payload/overpayment rejected | Other payment methods and independent cashier operations |
| Refund/accounting | Partial 20/100 then full return; replay; forged audit rejected; blind close with permission denial then owner grant | External money return intentionally not exercised |
| Ledger reconciliation | After partial: payment/movement 80, commission 12, lounge net 68; after full: net/payment/commission 0, drawer 100 in/100 out, two reversals/four audits, closed shift | Hosted compatibility unverified |
| RPC/table names | All 125 Mobile and 269 Dashboard literal call sites resolve against local functions/relations | Not exhaustive payload/response, dynamic-call or permission verification |
| Realtime/Storage | Authenticated WebSocket join and Storage API respond | Postgres-change delivery, receipt buckets/policies/upload absent/unverified |
| Notifications | Actual bundled WAV loads; PCM/header regression passes | Audible browser/hardware and external FCM delivery unverified |
| Edge Functions | 87 Node contracts pass against copied source | Runtime disabled; Deno/module cache and local Edge acceptance pending |
| Applications | Both `lib/main.dart` Web builds succeed using same local backend; served assets/local CanvasKit and CSP checked via HTTP | Browser tool fails at initialization: `failed to write kernel assets ... os error 3`; no fresh UI/emulator/device E2E claim |

Synthetic refund attestations moved no external money. Completion is not
collection, proof is not verified collection, and cancellation is not refund.
Notification transport is explicitly local-suppressed; rows are real, delivery is not.

## Combined checks actually run

- `flutter analyze --no-pub --no-fatal-infos`: no issues in both repositories.
- `flutter test --no-pub`: Mobile **647 pass / 1 skipped**, Dashboard **1357 pass / 2 skipped**.
- Changed Dart files format check: unchanged; `git diff --check`: passed.
- Both main Web builds: `flutter build web --no-pub --no-web-resources-cdn --dart-define-from-file=.env.dev-local.json`: passed. Mobile retains existing WASM compatibility/missing Cupertino font warnings; build success is not icon/render acceptance.
- Native PostgreSQL 17.11 focused suites: manual refund **39**, payout reconciliation **35**, custody **17**, partial cash **48**. Commands: `PLAYSPOT_NATIVE_PG_PORT=55499 node supabase/tests/NAME.test.mjs`; exact names and summaries in evidence.
- Canonical Edge Node tests **87 pass**; local server boundary tests **2 pass**.
- Historical payout counts reconciled against actual logs: 32/32 then 35/35; three serialization checks added in `aa8628f4`. No test changed to match a count.

Sanitized reports, exact log hashes and final summary lines are in
[evidence/dev-consolidation-20261031](evidence/dev-consolidation-20261031/validation-logs.json).
Full logs remain in workspace `outputs`; accounts/status with keys are excluded.

## Delivery and remaining material blockers

Both integration branches are temporary implementation tools. Final reviewed
implementation commits were fast-forwarded normally into the already checked-out
real local dev worktrees without conflicts: Mobile `eacb0b1f855075605a8f5af9ec9be1a39427b490`,
Dashboard `a54ad29acd58873d7f34653bacef452b308f59f7` (including combo merge `e63e0c82`).
Mobile push succeeded and independent `ls-remote` confirmed that SHA. Dashboard
remote remains `6113da82`. Original dirty-checkout hashes remain unchanged.
Warm startup and Dashboard offline launch validation also pass from the committed
real dev worktrees. No reset/rebase/unrelated history rewrite.

A focused post-integration fixture check caught deny-wins alias collisions:
cashier `get_my_permissions` normalized billing, booking/room view and shift-open
to FALSE despite the old-key grants. The new fixture helper grants all known aliases
of those five intended capabilities through the real owner RPC, then verifies
the actual client normalization returns TRUE. Refund completion aligns the close
alias after its original denied-close check. Existing zero-net refund reconciliation
and replay remain correct. This changes local fixture setup, not client security or
Production role defaults. See `dev-cashier-alias-alignment-20261031.json` and
`dev-final-aligned-refund-20261031.json` in the evidence directory. No database
baseline change or new clean environment was needed for this focused correction.

Remote CI for `eacb0b1f`: formatting succeeded and backend-fixtures succeeded;
the quality/build job was still running at this checkpoint:
https://github.com/salahaldensherief/playspot_V2/actions/runs/41218010198.
Do not claim final remote CI success from this intermediate status.

Mobile workflow contains build/test jobs and no deployment. Dashboard's separate
Vercel Git integration triggers Preview on dev push; prior approval was specific
to `ec1f4a4e` and does not cover this change. Hold Dashboard remote push pending
owner approval of the final exact commit and Preview effect. Never bypass it.

Remaining: local Storage bucket/RLS definitions have no canonical replayable source;
do not fabricate open upload policies. Edge runtime/module isolation and actual
browser/installed-device financial journeys remain acceptance gates. Historical
Mobile checkout-recovery PR #72 remains outside dev pending resolution of its
unknown/non-committed recovery state; it was not blindly merged during bootstrap.
Native device-control proposals remain simulated/outside this focused milestone.
Production backup, effective-schema compatibility and migration-ledger reconciliation
remain unverified and out of current authorization; no hosted compatibility claim.
