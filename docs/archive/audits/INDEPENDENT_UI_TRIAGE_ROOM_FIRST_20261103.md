# Independent UI triage and Room-First consolidation — 3 November 2026

Local source and synthetic56821/56822 only. Production/release HOLD.
Original RC artifacts and DeepSeek standalone snapshots/patches preserved.
This is not a statement that all historical7P1/13P2 items are accepted.

5 November cashier acceptance update: Dashboard24e78730 actual Bookings Details
and StationControlDrawer each collected one separate synthetic100EGP booking.
Independent reads reconcile100payment/15commission,10000minor movement/1500commission,
100 shift entry and one canonical receipt per booking. End play was unpaid; UI
Paid and no recollection action after successful receipt.13 rollback-only safety
groups pass (authorization/shift/failure/idempotency). See canonical handover.
Dashboard1fa291e4 fixes confirmed manual-create room refresh: real browser on
9November shows PC4 Occupied and occupancy2/45 without reload.17 focused tests,
2-item analysis and release Web build passed5November. Active Sessions KPI still
shows1 while feed2; remains OPEN pending focused trace. AR missing-destination
400x900 was actually inspected5November: warning visible and Submit proof disabled.
Evidence: canonical handover and P1-branch-20261103 captures/reports. This does
not establish Android keyboard/device acceptance or resolve all historical findings.

## Reviewed integration

Mobile baseline573f8392/runtime fbd5b271; backend a3481ebf (read authorization)
then d537df4e (owner-scoped activities and optional-activity accepted quotes).
Dashboard a463c662 over e925928a, branch codex/branch-context-isolation-20261103.
Mobile integration branch codex/core-release-consolidation-20261103.

DeepSeek17-file batch1 patch was inspected and applied selectively/adapted, NOT
its standalone initial snapshot commit. That snapshot omits legitimate tracked
files and must never replace the repository. Adaptations beyond its patch:

- Receipt/proof wording requires actual successful storage AND server attachment,
  not payment-method/deposit flags. Request success does not claim collection or
  universally assume moderation/confirmation; the canonical booking status wins.
- Room-only confirmation forwards the same accepted quote token and cannot retry
  a stale price without refresh and another explicit confirmation. Legacy servers
  without a token remain compatible for ordinary bookings; activity-token guard
  is retained. Backend migration precedes new accepted-quote clients.
- Existing price preview resolver accepts an activity base override. It remains
  a preview; final pricing/deposit come from canonical checkout. A single-room
  quote cannot replace multi-room totals. Room subtotal and total with add-ons
  have distinct estimate labels, including activity selection.
- Home/Search show errors with retry instead of reporting failure as no matches.
  Filtering retains known selected rooms and removes dangling IDs; removing the
  activity returns to the ordinary room price without changing room data.

Visual-polish packages10/11 are preserved but NOT blindly applied. In particular,
the global PriceWidget change uses raw Text contrary to Mobile guidance and its
currency clamp can have inverted limits for small explicit font sizes. Decorative
chip/icon changes and golden deltas are not release-critical evidence. No golden
references were updated. Sidebar/card typography proposals require actual rendered
comparison before adoption; screenshot claims from another agent are not ours.

## Room-First actual implementation

Existing rooms, activity_types and room_activities are reused. Owners create/edit
custom activity/game labels inside their lounge via save_owner_room_activity;
global catalogue stays super-admin-managed. Cross-lounge assignment and ownership
move fail at triggers even for privileged room writers. No new device/booking
engine. The logical resource remains a single canonical room with a singular
nullable device_type and shared occupancy schedule; this is not a physical-device
inventory/hardware verification. New non-gaming rooms can have no activities.

Dashboard room dialog: zero activities allowed, empty catalogue is informational;
owner Add/Edit activity controls use existing dialog and scoped RPC. Scope survives
DTO/cache. Foreign custom catalogue entries are excluded from room assignment UI.
Existing equipment/type, hidden settings and pricing modes are preserved. Price
overrides still use existing configuration RPC; unassigning an activity does not
delete its catalogue row or alter earlier booking snapshots.

Mobile: existing optional activity selector and room-first routes retained; empty
choice clears selection. Activity discovery remains a preselection/filter that can
be removed. No fake activity is inserted into legacy rooms/bookings/history.

## Independent audit disposition

| Audit | Current disposition / evidence |
|---|---|
| P1-1 branch context | Rooms/live overview/shortcuts fixed and earlier real A/B rendering checked. Pricing uses selected branch/access revision; Open Time uses captured session permission. Dashboard d7d706ae/f0415079 now scope topbar, refund dialogs and history/report late responses;47 focused tests pass. Owner B room save/reopen accepted on f041. Other updated sibling interactive acceptance remains open. |
| P1-2 pricing edit | Confirmed full-row defaults destroyed hidden fields. Preserve roomId/spaceTypeId/isActive/priority; AR/EN edit and stale confirmation tests pass. |
| P1-3 Open Time fetch failure | Independent review rejects suggested base-price fallback. Fetch failure intentionally fails closed and existing retry exists. Branch-policy and stale authorization corrected; no claim that a failed fetch is a usable session. |
| P1-4 All Lounges | Reviewed clearFilters resets city AND activity; regression passed. |
| P1-5 multi-room quote | Confirmed first-room quote consumed as aggregate. Limit that quote to one room and ignore it in multi-room preview; two-room300 vs first-room90 regression passed. Canonical checkout still quotes all requested rooms. |
| P1-6 request/receipt claim | f4abadd0 XFile/binary upload + same-booking recovery;34 targeted tests passed. Actual Web recovery of06ffe3f0 displays private image,8 API/accounting groups prove one unpaid booking and zero financial side effects. Blob read also required local CSP correction,3 tests. No actual money or owner approval claimed. |
| P1-7 hidden activity price/two totals | Activity estimate/final-server notice and separate subtotals retained.24923e21 fixes canonical final_total parsing and ordinary-room deposit. Actual room-only100/20 and selected custom activity60/12 journeys accepted on f4abadd0. Clearing activity restores100; actual booking45e6d1bd history preserves agreed60 after owner sets80. Synthetic proof is pending/unpaid, not collected funds. |
| P2-1 hourly placeholder | Reviewed literal hourUnit replaces audited parameterless hour calls. |
| P2-2 locale | Reviewed date/time/duration/history batch; quick-rebook duration residual still to inspect. |
| P2-3 status/payment copy | Pending translation corrected; request copy no longer universally equates arrival or proof with confirmation/collection. Real lifecycle acceptance remains separate. |
| P2-4 errors/filter selections | Source fixed; known-selection/dangling-ID and request-race tests passed. Rendered error/retry states pending. |
| P2-5 discount preview | Reuse existing promotion resolver with activity base;60 minus20%=48 unit test passed, labelled starting preview. |
| P2-6 clamp/reason | Cash reason patch reviewed/integrated. Silent duration-clamp feedback remains open. |
| P2-7 KPIs | systemHealth zero subtitles confirmed in current source. Actual shift collection vs booking-total semantics require review; do not relabel expected revenue as collection. Open. |
| P2-8 pricing delete/value | Confirmation added. Finite positive multiplier/fixed; percentage greater than-100 (legitimate negative discounts preserved). More rendered/delete/validation acceptance pending. |
| P2-9 pricing navigation | Sidebar/title discoverability still to verify/fix; room activity-pricing controls are independently accessible. |
| P2-10 responsive/contrast/RTL | Pricing drawer directional alignment corrected. 1366x768 clipping/contrast and other targets remain manual gates. |
| P2-11 scanning/truncation | Visual proposals preserved; original room table and sidebar not declared accepted. |
| P2-12 empty/clipped Mobile | Hero/login/date-strip rendered checks still pending; no fabricated screenshot acceptance. |
| P2-13 subtotal label | Reviewed activity-aware original-price label integrated. |

P3 items remain deferred behind core blockers. Do not count source-only fixes or
mocked widgets as authenticated rendered acceptance. The existing owner approved
design was retained; no redesign or new dependency.

## Actual local checks

- PostgreSQL read authorization:23 scenarios/46 RPC cases, apply-local result;
  owner B list/page200; denied cashier B list/page403, actual password Auth.
- Room-First PostgreSQL:22 groups; room100/deposit20; custom60/deposit12;
  rate80/removing assignment preserves60; base110 preserves earlier100 and rejects
  stale quote; replay conflict, active/owner/branch/assignment denials; no collection.
- Existing activity checkout28 and financial integration13 groups passed after
  new local deltas. No historical migrations replayed or ledger marked applied.
- Dashboard70 bounded tests on integration plus9 final changed guard/editor/room
  tests passed (overlapping, NOT79 distinct). Final changed-source analysis clean.
  Release Web a463c662 build passed121.2s; optional Wasm dry-run warnings only.
- Mobile63 bounded regression tests passed, then updated checkout16 passed
  (overlapping) including proof attachment truth. Changed-source analysis clean.
  Final artifact/rendered acceptance remains pending at this source checkpoint.

Evidence outside Git: D:/PlaySpotFilmCapture/P1-branch-20261103. No credentials,
service keys, private account files or generated configurations committed.
Next: render new candidate against only synthetic local stack; finish remaining
branch consumers, cashier lifecycle/receipt and Room-First interactive acceptance,
then close remaining audit gates before freezing a new RC. Bridge stays separate.
