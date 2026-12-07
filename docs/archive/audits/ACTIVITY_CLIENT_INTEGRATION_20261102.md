# Activity booking vertical slice — 2 November 2026

## Newer feature-gate evidence (read before the original checkpoint below)

Backend `a847effe`, preceded by branch guard `6393167f` and Open Time `833bc9b0`;
Dashboard `139ef002`, preceded by Open Time client `5390632a`. Mobile postpay
source is `764d40f9`; Android manifest-only follow-up is `fd11bdc0`. Final frozen
artifact/acceptance evidence: RELEASE_CANDIDATE_GATES_20261102.md.
No hosted source or backend changed.

Remaining named functional gates now have isolated API/database evidence:
activity Open Time frozen rate/rounding/max-duration/closing/collection19 groups
and authenticated concurrent start5; branch permission/revocation14; no-deposit
activity booking31; independent actual-client ledger/concurrent transfer4 groups.
Combined regressions repeated only because canonical pricing/session functions
changed: pricing28 +finance/refund13 +branch14 +Open Time19 passed. Mobile46 and
Dashboard45 focused tests passed. These counts are different levels, not a claim
of browser/device acceptance. Full analysis clean, format727/1149 unchanged.

Actual new synthetic no-deposit branch: Dashboard owner creates room/base100,
sets mixed/cards60 -> Mobile authoritative quote60/deposit0 with explicit postpay
flag -> canonical confirmation and retry (no sender or proof invented) -> Dashboard
paginated/live reads, start/retry, complete unpaid, final-transfer attestation60 ->
lost ACK/data-source recreation/retry -> Mobile history activity/agreed60.
Independent SQL confirms one payment/movement/shift, commission9, lounge51.
Two simultaneous different settlement IDs collect once; the winner safely replays.
This is lounge-held synthetic transfer attestation, not bank verification.

New postpay method is intentionally narrow: only completed explicitly agreed
no-deposit activity with no previous collections. Existing mixed/partial settlement
continues via canonical cash; historical/mixed final electronic transfers require
reconciliation and cannot use legacy approval. Refund10 gives payment/movement50
and commission7.50; electronic reversal10 is linked to its shift separately from
gross collections60 and never creates a cash-drawer expense.

New source migration order and private fixture phase commands are in
tooling/dev-stack/README.md. Reports under existing evidence directory are
no-deposit-activity-20261102.json, *combined-20261102.json and postpay-*-20261102.json.
Existing runtime/storage preserved, no schema rebuild or migration repair. Both
historical duplicate version pairs are unchanged. Production and public RC HOLD.

The older statement below that explicit activity Open Time is gated is superseded
by this new bounded implementation; it must not be treated as current status.

Local implementation and authenticated client/API evidence, not interactive UI or
hosted compatibility acceptance. Production HOLD; no hosted access, push or deploy.

Source: backend/read `81ca0bf4`, financial/discovery follow-up `4b29fee1`, Mobile
`fedc02841739af5669678d585d0586feee83e3de`, Dashboard `44a5b149` (both local
review branches; dev/main unchanged and no remote changes).

## Connected behavior

Dashboard's real room editor opens reusable owner pricing controls backed by
`get_room_activity_pricing` / `configure_room_activity_rates`. Unified uses room
base prices, activity-specific requires explicit enabled rates, mixed inherits
base prices where an override is absent. Existing room activity/game assignments
use the established catalogue. Changes to assignments must be saved first.
Pricing writes never include device/equipment/screen/controller fields. The actual
client regression compared equipment before/after all three modes successfully.

Mobile uses the enriched room catalogue and existing discovery/screens. Per-room
activity IDs survive room selection, schedule, checkout and quick rebook. Native
controls display activity base-rate previews; the canonical checkout is the price
authority. Required activity deposits disable cash reservation bypass. Checkout
shows total, due deposit and later balance separately; proof upload is not payment.
Confirmation sends the server-issued quote token; retries retain it. A stale quote
requires refresh and another explicit customer confirmation. Booking cards/receipts
and the actual history data source read the immutable activity/rate snapshot.
Legacy no-activity bookings remain supported. Explicit activity Open Time is gated.

## Two additional forward changes

Apply only after the three existing activity migrations, in timestamp order:

1. `20261101231853_activity_discovery_starting_rates.sql`: existing invoker discovery
   uses eligible activity prices rather than advertising unrelated room base prices.
   Location, availability, pagination and existing search/category inputs are retained.
2. `20261101231957_verified_activity_deposit_session.sql`: an existing start-session
   guard rejected canonical verified partial electronic deposits. It now accepts
   the verified movement-backed net deposit, retaining active actor/permission checks.
   An activity reservation requiring a positive deposit cannot select cash to bypass
   it. Starting/completing sessions never collects the outstanding amount.

Both were tested and applied only to the existing disposable local database.
Their hashes match the preserved local-apply evidence. Historical migrations and
the two known duplicate version pairs were preserved unchanged.

## Actual evidence

API/DB `127.0.0.1:56821/56822`, PostgreSQL 17.11, dedicated WSL
`PlaySpotAcceptance20261030`, disk `D:/PlaySpotIsolated20261030/wsl`, daemon
`a5425fa1-5622-4997-8e86-a80a06cec53d`, data-root `/var/lib/playspot-docker`.
Daemon and relay resumed after session interruption; no rebuild, reset or reseed.

Sanitized evidence under `evidence/dev-consolidation-20261031/`:

- `activity-financial-integration-20261102.json`: 10 rollback-only groups, discovery
  60 rather than 100, matching text search, disabled exclusion, cash bypass denial,
  manual deposit 12, unverified start denial, verified start, completion, final
  cash 48 and safe replay, independent totals. Not actual bank verification.
- `activity-booking-contract-20261102.json`: 28 installed-schema groups passed;
  financial/security/snapshot/legacy regressions, all synthetic changes rolled back.
- `activity-dashboard-client-20261102.json`: real owner Auth + Dashboard repository,
  actual room creation, unified/specific/mixed configuration and equipment retention.
- `activity-mobile-client-book-20261102.json`: real Mobile Auth, discovery/room data
  sources, quotation 60/deposit 12, canonical booking, same-token replay, actual
  Storage-service proof upload and attachment, snapshot decoding.
- `activity-dashboard-rate-change-20261102.json` and
  `activity-mobile-client-rate-change-20261102.json`: real Dashboard changes to 80;
  Mobile rejects quote 60, fresh quote 80/deposit 16, earlier booking stays 60.
- `activity-mobile-history-20261102.json`: actual history data source retains the
  selected activity and agreed 60 after rate change and settlement.
- `activity-dashboard-settlement-20261102.json`: actual cashier data source denies
  unverified start, verifies synthetic deposit, starts session, canonical completion
  RPC, deliberately loses successful cash response, retries through the operation store.
- `activity-client-ledgers-20261102.json`: independent read-only SQL proves one
  booking, two movements (1200 transfer + 4800 cash), one aggregate payment, two
  shift entries, gross 6000 = commission 900 + lounge net 5100. No double collection.

- `activity-refund-regression-20261102.json`: 13 installed-schema financial groups,
  including the original ten plus refund approval (no return yet), actual synthetic
  cash reversal/replay (one reversal), and snapshot/net payment/commission/shift
  reconciliation. Rollback-only fixture; no external funds. No schema was reapplied.

Client checks: Mobile 37 distinct targeted tests passed (17 checkout/models/rebook,
18 room/discovery/selection regressions, 2 AR/EN widgets at 360px/text 1.6).
Dashboard 11 distinct room tests passed; the six pricing tests were subsequently
verified with real AR/EN translations at 440px/text 1.6. Full Mobile analysis clean;
Dashboard full analysis exited 0 with one test-only style info, subsequently fixed
and targeted analysis clean. Format checks passed. Both main JS release Web builds
passed; existing optional Wasm and Mobile Cupertino font warnings are recorded.

The six earlier real HTTP concurrency groups in the 1 November report remain
separate unchanged evidence; they were not needlessly rerun or counted as new.
The initial Mobile local call failed while the daemon was stopped; resuming the
verified dedicated runtime resolved it. A test-only filename rejected by Storage
RLS was replaced with the application's existing StorageService/canonical path;
no policy was relaxed. Final client phases passed.

## Reproduction

Use existing private directory and public-only ignored client configs. Never print
private JSON, paste credentials into commands or use hosted URLs.

1. `node tooling/dev-stack/prepare-activity-client-fixture.mjs PRIVATE` prepares a
   separate synthetic branch, not the existing 40-station fixture. The baseline's
   global user/permission uniqueness prevents reusing one cashier in two branches;
   a separate synthetic branch cashier is stored privately. Existing accounts kept.
2. Dashboard `flutter test --no-pub test/local/activity_pricing_local_acceptance_test.dart`
   with `PLAYSPOT_LOCAL_TEST_DIR=PRIVATE`, stage `configure`.
3. Mobile `flutter test --no-pub test/local/activity_booking_local_acceptance_test.dart`
   with the same directory, stage `book`.
4. Dashboard stage `change-rate`, then Mobile stage `verify-rate-change` before the
   held quote expires. These phases intentionally mutate only synthetic records.
5. Dashboard stage `settle`, then Mobile stage `read-history`.
6. `node tooling/dev-stack/verify-activity-client-ledgers.mjs PRIVATE REPORT`.

Set `PLAYSPOT_LOCAL_TEST_REPORT` to a new evidence file per phase. Private state
retains booking/quote/hold identity before mutation; do not erase it for a retry.
Already-paid settlement reruns are state assertions, not a second lost-ACK trial.
For a new complete trial use a separately prepared synthetic fixture; do not reset
the database or silently overwrite prior evidence. Ordinary CI skips opt-in tests.

## Remaining acceptance and release gates

- Real browser/installed-device interaction was not executed. Approved UI tooling
  previously failed initialization; do not substitute widget tests for UI E2E.
- Activity-specific Open Time remains explicitly unsupported, legacy Open Time kept.
- Global staff-permission uniqueness is a confirmed separate multi-branch P1; this
  slice did not change authorization architecture to work around it.
- Refund writers/payouts remain existing reviewed contracts. Activity deposit, final
  collection and synthetic refund effects are verified locally; external transfer
  return, full payout lifecycle and interactive financial UI acceptance are separate.
- No-deposit, non-cash-only reservation settlement remains a broader financial gate.
- Production recovery backup, effective hosted compatibility, two historical version
  collisions, migration ledger and release ordering remain unresolved HOLD gates.

Continue RC stabilization with local compile/analysis and authorized device/manual
acceptance. No Production/Staging, push, migration repair, deployment or Play upload.


## Final RC compile preservation

Mobile runtime source `fedc02841739af5669678d585d0586feee83e3de`; subsequent
`ee7a6a39` changes tests/evidence only. Full final analysis clean, 726-file format
check unchanged; final main Web build passed in157.9s. Dashboard `44a5b149` main
Web build passed in105.3s, 1147-file format check unchanged, final targeted analysis
clean. No CI run claimed.

Signed Android LOCAL ONLY APK built successfully in134.9s from unchanged runtime
source, using existing upload signing (apksigner verified certificate against the
recorded public fingerprint). Stored outside Git at
`D:/PlaySpotReleaseDelivery/20261102/PlaySpot-1.0.0+1-activity-fedc0284-LOCAL-ONLY.apk`.
83,992,570 bytes; SHA256
`8E93B90285F4F7E32A2DDDDA38A002ABCDD118754725C985DC82969D57A13C40`.
Manifest com.playspot.client.local, version1.0.0/code1, min24/target36, Firebase
provider disabled. Established app identity is unchanged; this is the existing
explicit local opt-in, not a store or Production deliverable. No device launch.

Command: `flutter build apk --release --no-pub --android-project-arg=localAcceptanceBuild=true --dart-define-from-file=.env.dev-local.json`.
No debug-signing override. Existing output was copied to a unique external backup
before the first build; keys/credentials and previous delivered artifacts preserved.
See activity-rc-builds-20261102.json for exact public certificate and warnings.

Device loopback is the device itself. A future explicitly selected USB device needs
`adb -s DEVICE_SERIAL reverse tcp:56821 tcp:56821` before local API acceptance;
this command was not executed. No hosted fallback. Flutter's
[network policy guidance](https://docs.flutter.dev/release/breaking-changes/network-policy-ios-android)
distinguishes Dart-owned sockets from platform-native HTTP. No speculative global
cleartext exception or platform security relaxation was added.
