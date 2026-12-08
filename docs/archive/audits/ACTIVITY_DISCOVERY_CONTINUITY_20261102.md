# Activity discovery to booking continuity — 2 November 2026

Backend source `a92e9c53f082a011ef6331b4302978878f1d986c`, after `c8db0225`;
final Mobile `fbd5b271c9fa34a2fa2b2b89e3c9fc2dd212a6f2`. Final artifacts
and exact hashes are recorded in the canonical handover and RC gates report.
Dashboard remains `139ef002` unchanged.

## Confirmed defect and fix

Home activity filters and game/activity text search returned a matching lounge and
starting price, but both real cards passed only the LoungeModel to lounge details.
The model discarded all activity intent, details initialized the unfiltered
catalogue, and the room card showed the unrelated base rate100 instead of Cards60.
Selecting a category and refreshing also loaded the unfiltered catalogue.

Forward-only `20261102211000_activity_discovery_selection_context.sql` adds optional
`discovery_activity_ids` to the EXISTING discover_lounges JSON, with the existing
signature and old fields preserved. The shared invoker helper reuses the canonical
enabled/priced room catalogue and existing starting-price/legacy-category rules.
It returns null for ordinary/lounge-name/location searches, including Arabic names;
filtered activity/game searches return distinct eligible IDs. No client guesses a
match by translating text, no financial calculation/booking engine was added, and
no privileged execution, RLS bypass or write was introduced. Projection enrichment
is bounded to the existing ranked/paginated result. Preimage guards reject unknown
starting-price/discovery definitions. Historical SQL is unchanged.

LoungeModel preserves the optional IDs through serialization/cache/navigation.
Details requests the single canonical activity filter where unambiguous, retains
it on refresh, filters multiple matches using current server catalogue options,
and clears stale room selections. Explicit All/category selection replaces the
discovery context. A unique per-room match reaches existing BookingDetailsParams
and canonical checkout payload; ambiguous matches retain explicit activity choice.
Rate previews use the selected server catalogue rate, or a clearly labelled From
minimum for multiple matching activities; an activity override is not labelled as
a discount. Legacy results without metadata retain ordinary PlayStation behavior.

## Actual verification

Final follow-up preserves valid multi-room selections across room-section display
filters: share only the discovery predicate with booking eligibility/refresh. A
regression reproduced the false denial first;35 selection/state/race tests,
affected analysis and actual anonymous/customer-to-quote phase passed afterward.
The latest canonical package supersedes a92e9c53 artifacts; older files retained.

- 10 PostgreSQL17.11 groups passed in review/rollback mode; only this reviewed new
  migration was then applied to preserved loopback56822 and the same10 groups
  passed against the installed definition. These are10 unique groups, not20.
- Existing13 discovery/deposit/session/collection/refund/accounting groups passed
  against the installed schema; fixtures rolled back. No re-export/rebuild/replay.
- Mobile80 focused tests passed across the previous46 and affected discovery,
  lounge-race/availability/selection suites. Additional final rate/widget checks
  passed12 (overlapping evidence, not92 unique tests). Full analysis exited0 with
  three style infos, corrected; final affected-source/test analysis clean.
- Formatting728 Mobile files unchanged after formatting; diff --check clean.
- Actual Mobile client stage `discovery`: fresh anonymous discovery plus real
  synthetic customer Auth, category/text search -> decoded catalogue/context ->
  actual presentation booking selection -> canonical server quote60/deposit0.
  Temporary future hold released in finally. No booking/collection/reset, no
  changed account, and original private fixture/state files preserved.
- First test-harness attempts used a wrong four-argument configuration signature
  and a synthetic SQL anonymous GUC with empty UUID; corrected to the actual
  three-argument RPC and real fresh anonymous HTTP client. Failed attempts rolled
  back and are not counted as passing evidence; no Auth helper was weakened.

Reports: existing `evidence/dev-consolidation-20261031/activity-discovery-*20261102.json`.
Reproduction:

```powershell
node tooling/dev-stack/activity-discovery-context-contract.mjs PRIVATE REPORT --review-change
# Run this ONLY before installation, after review and successful rollback tests:
node tooling/dev-stack/activity-discovery-context-contract.mjs PRIVATE REPORT --apply-reviewed-only
# On the existing installed stack use this instead; never replay the migration:
node tooling/dev-stack/activity-discovery-context-contract.mjs PRIVATE REPORT --installed-local
```

Set PLAYSPOT_TEST_RUNTIME to the existing pinned pg runtime. The script rejects
any non-loopback URL/port and requires the synthetic-only marker and PG17.11.
Actual client: set PLAYSPOT_LOCAL_TEST_DIR to the preserved private directory,
PLAYSPOT_ACTIVITY_STAGE=discovery, optional PLAYSPOT_LOCAL_TEST_REPORT, then
`flutter test --no-pub test/local/no_deposit_booking_local_test.dart`.

This is Auth/API/presentation-state evidence, NOT interactive browser or physical
device acceptance. Reuse unchanged Open Time/branch/postpay/Dashboard evidence.
No hosted access, push, main change or deployment. Feature acceptance/public RC/
Production/Google Play remain HOLD for the documented manual, environment,
recovery/schema, migration-collision and policy gates. Feature freeze: final Mobile
local artifacts rebuilt at fbd5b271 and unchanged Dashboard artifact reused. See
RELEASE_CANDIDATE_GATES_20261102.md. Do not start Bridge.
