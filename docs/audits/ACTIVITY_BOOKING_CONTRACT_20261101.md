# Activity-priced canonical booking — local evidence, 1 November 2026

Production HOLD. No hosted connection, push, deployment or historical migration change.

## Implemented

New forward-only migration `20261101154501_activity_booking_price_contract.sql`
depends on preserved draft `20261101150330_room_activity_rate_configuration.sql`.
It extends the existing interval algorithm (peak/off-peak segments unchanged),
checkout quote, canonical creation, clamp snapshot and fixed extension paths.
The legacy interval signature delegates to that same algorithm with no activity.
No new occupancy or financial engine/table was introduced.

Optional room-request keys: `activity_id` and, only at confirmation,
`activity_quote_id` returned by `quote_my_booking_checkout`. Both existing public
checkout signatures remain unchanged. A private actor/hold-bound full quote is
recompared at confirmation; changed rates, rules, promotions or deposit policy
raise `CHECKOUT_PRICE_CHANGED` (40001). Same-token identical retries return the
original result, including after its hold is released. Changed replay input fails.
The existing room advisory-lock order, holds and exclusion constraint remain the
single occupancy schedule, independent of activities.

`bookings.selected_activity_id` is nullable for legacy clients and immutable on
update. The existing `pricing_snapshot` stores the activity, agreed rate, revision,
period segments and agreed deposit policy; status/payment/canteen updates retain
it. Future confirmation uses that policy rather than a later owner configuration.
Deposit amounts use the existing percentage/rounding rule, after canonical
promotion/extras/voucher allocation. A due deposit never creates a collection.
Explicit activity selection on Open Time fails closed pending separate approved
snapshot integration; legacy Open Time remains on its existing path.

An actual moderation test exposed a pre-existing constraint mismatch:
`confirm_future_booking_request` inserted unsupported notification types
`booking_confirmed`/`booking_rejected`. It now uses the supported `booking_status`
and retains the event in metadata. The synthetic moderation fixture actually
executes the RPC; it is distinct from checkout's existing confirmed/pending cash
lifecycle and is not described as automatic future moderation.

The canonical room stores one scalar `device_type`, one control/relay setup and
one equipment configuration. No gaming-device collection/entity exists to permit
multiple devices per room. `tournament_stations` describes tournament assignments,
not additional room hardware. No equipment field or historical row was rewritten;
non-gaming rooms remain legitimate.

## Actual local verification

Environment: preserved WSL PlaySpotAcceptance20261030, Docker data root
`/var/lib/playspot-docker`, internal project network, API/DB 127.0.0.1:56821/56822,
PostgreSQL 17.11. Nine core services/loopback listeners verified. No reset/reseed.
The two reviewed changes were applied atomically only to this synthetic stack,
without changing its migration ledger; hashes are in the local-apply JSON.

Commands (set PLAYSPOT_TEST_RUNTIME to the existing pinned pg runtime):

```powershell
node tooling/dev-stack/activity-booking-contract.mjs PRIVATE REPORT --installed-local
node tooling/dev-stack/activity-booking-concurrency.mjs PRIVATE REPORT
node --check tooling/dev-stack/activity-booking-contract.mjs
node --check tooling/dev-stack/activity-booking-concurrency.mjs
node --check tooling/dev-stack/apply-activity-contract.mjs
git diff --check
```

The contract probe before local apply also previewed both migrations inside one
rollback-only transaction. Installed mode never replays them. The isolated apply
tool refuses existing configuration and requires `--apply-local-reviewed`; it is
not a hosted migration procedure.

Evidence directory: `docs/audits/evidence/dev-consolidation-20261031/`:
- `activity-booking-contract-20261101.json`: actual canonical RPC/trigger assertions,
  rates 100/60/80, booking and immutable snapshot 60, deposit 12, stale quote denial,
  replay, inactive/Auth-banned/unauthenticated users, wrong owner/hold, maintenance,
  disabled/unassigned activities, legacy booking 100, peak segments 60/120 => 90,
  promotion => 81 and deposit 16.20. Test mutations roll back.
- `activity-booking-concurrency-20261101.json`: 6 actual authenticated API groups,
  owner/cashier/customer GoTrue login, simultaneous duplicate confirms (one row),
  different-activity room race (one winner), rate/confirm race (old agreed price
  or explicit stale rejection), independent zero-collection assertions. Only
  synthetic test rows are retained; no credentials/tokens appear in evidence.
- `activity-contract-local-apply-20261101.json`: exact locally applied file hashes.

## Still open

Backend quotation/creation/snapshot milestone has executable local evidence;
customer-facing feature is NOT complete. Dashboard owner pricing controls and
Mobile selection/quote token/deposit/details must use this contract. Game assignment
and activity-sensitive discovery prices also need integration. No browser or
installed-device acceptance is claimed. Activity-specific Open Time remains gated.

Financial writers/refund functions were not changed or broadly retested. Real
manual-transfer execution, refund/settlement journey, hosted compatibility,
restorable Production backup, historical migration-version collisions and release
ordering remain independent HOLD gates. Source preimage checks intentionally fail
on an unknown hosted definition instead of silently overwriting it.
