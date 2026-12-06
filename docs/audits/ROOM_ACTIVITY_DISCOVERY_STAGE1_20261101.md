# Room activities / game discovery — bounded stage 1

Local-only implementation, not the complete flexible-pricing feature or a release.
Preserved ef83a85d / 19500f38 and both historical version collisions. No hosted
access, main change, remote push, deploy or UI automation in either stage.

## Preceding live booking contract alignment

- Mobile/backend commit **350d4ae32faee589622a01d86164cb985c4661e7**.
- Dashboard consumer regression **bf921c60ed628d1d42dc8c7086ab497d9fe14c39**.
- New forward delta `20261101135552_live_booking_consumer_fields.sql` was applied
  only to the existing synthetic PostgreSQL 17.11 stack at API/DB 56821/56822.
- Adds date, UTC schedule, payment status/method, Open Time flag/start/close/snapshot,
  check-in and canteen notes, preserving all existing invoice values. No fabricated
  collected/due fields. Prefix containing active/Auth/branch guards and ACLs stays
  byte-for-byte unchanged; unknown projection preimages fail closed.
- Found a real type mismatch in the older source schedule expression: effective
  start_at is time, while COALESCE fallback was timestamp. Derive schedule from
  canonical date/start_time/end_time, explicit lounge timezone and overnight rollover;
  no physical column type or lifecycle change. Applied local fields, UTC and
  overnight checks passed; customer/disabled owner denied; fixtures rolled back.
- Dashboard focused caller tests **5/5**, including Open Time/partial/mixed/note
  parsing and visible RPC denial without weaker table fallback. This is mocked
  Flutter contract evidence, not browser or authenticated cross-client acceptance.

## Activity feature implementation

- Backend/Mobile **640e7dfd78fa2e7ce9b0d2d7a5752c6c8a520168**.
- Dashboard **76165899d2791c8bbf1be45c06c6e91712c8efb8**.
- Reuse existing activity_types and room_activities, not a duplicate game catalogue.
  A named game can be an assigned activity catalogue record; categories stay data,
  not a closed client enum. Synthetic test titles were rolled back, not installed
  as real games or permanent reference data.
- New forward delta `20261101140141_room_activity_title_discovery.sql` extends only
  discover_lounges text search to assigned activity/game name/label, including Arabic.
  It requires an active room not in maintenance/deleted status. Existing lounge
  visibility predicates, invoker/RLS context, function signature, ordering,
  pagination, category filters, result structure and prices are retained. A match
  is discovery, not a reservation/hold or price guarantee.
- Mobile filtered room-catalog failures now propagate rather than falling back to
  an unfiltered list. Empty/malformed/denied/failed filtered responses cannot offer
  arbitrary rooms for the requested game/activity. Existing unfiltered legacy
  fallback is unchanged; booking eligibility/price remain server authority.
- Dashboard's reusable RoomActivitySelector searches activity labels/names/categories
  within the actual room-edit dialog. Hidden selections are retained. Existing
  audited room-save RPC, permissions, pricing fields and approved design remain.
  Existing Arabic/English search/empty translations are reused; no new dependency.

## Focused verification actually executed

1. `node tooling/dev-stack/activity-discovery.mjs PRIVATE REPORT --apply`:
   **7/7 semantic cases** on actual local PostgreSQL 17.11: English game match,
   Arabic activity match, eligible room, maintenance/deleted/inactive/unassigned
   exclusion. Invoker/ACL unchanged; repeat application idempotent. Synthetic
   catalogue/assignment/status changes rolled back; only reviewed new delta persists.
2. Mobile:
   `flutter test --no-pub test/unit/datasources/room_activity_filter_contract_test.dart test/unit/datasources/lounge_discovery_contract_test.dart --reporter expanded`
   **13/13 passed** (5 new filter cases + 8 existing discovery cases).
3. Dashboard:
   `flutter test --no-pub test/features/rooms/room_activity_selector_test.dart --reporter expanded`
   **2/2 passed**, LTR/RTL, English/Arabic search and retained hidden assignments.
   Tests use untranslated key fallback; production translation files contain both
   keys. This does not claim rendered locale acceptance or full form save E2E.
4. Targeted analysis of changed Mobile datasource/test and Dashboard selector/dialog:
   **no issues**. Targeted Dart formatting, Node syntax and diff checks passed.
   Offline pinned `flutter pub get --offline --enforce-lockfile` prepared missing
   Mobile dependencies; pubspec/lock unchanged. Seven generated registrants changed
   line endings only; normalized contents matched HEAD. Bytes preserved outside Git
   at `D:/PlaySpotIsolated20261030/delivery/generated-registrants-20261101-offline-pub-get`
   before restoring original checkout line endings. No user edits overwritten.
5. Existing source-preflight focused tests **3/3** reused after the legitimate new
   delta count; no broad Flutter/security audit rerun. No remote CI was triggered.

Evidence remains in the existing dev-consolidation evidence directory:
live-read-fields-20261101.json, live-read-fields-20261101-postapply.json and
activity-discovery-20261101.json. No credentials or customer data in reports.
Local baseline manifest now has **16** reviewed deltas. No fresh bootstrap was
performed; this remains a synthetic manifest, not a hosted apply list.

## Next bounded stage — NOT implemented/enabled here

1. Inspect the existing single room resource representation and enforce the owner's
   one-gaming-device invariant without miscounting controllers, games or non-gaming
   equipment. Preserve legacy room records; no unsupported hardware rewrite.
2. Add owner-scoped per-room activity rate configuration for unified, activity-specific
   and mixed/default-plus-override hourly modes, with explicit minor-unit validation,
   RLS/authorization and versioned rate snapshots. Confirm exact mixed-mode semantics
   against existing owner requirements before making them a stored business fact.
3. Carry selected activity through authoritative quote -> hold/create -> fixed/Open
   Time session, verify assignment and snapshot immutable prices. Old requests must
   retain their existing rate path; no retroactive repricing of existing bookings.
4. Add Dashboard controls and Mobile eligible-room/activity selection/quote display
   only with that tested server contract. Reconcile deposit/cash/refund/commission
   invariants before feature activation; discovery match alone must not select a rate.

Currently NOT delivered: per-activity prices, activity-specific booking selection/
snapshots, dedicated game administration, single-device enforcement or full UI/E2E.
No new web/native builds were produced; already-served saved bundles remain older.
Production release stays **HOLD**: recovery backup/effective hosted schema unknown,
duplicate historical migration identities unresolved and authenticated acceptance
pending. No readiness/deployment claim.
