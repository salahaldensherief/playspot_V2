---
project: PlaySpot
checkpoint_date: 2026-12-01
checkpoint_timezone: Africa/Cairo
status: p0_local_stack_pass; p1_financial_read_contract_implemented_and_tested_local; p1_same_booking_e2e_blocked_by_active_session_guard; visual_and_android_blocked; production_hold
mobile_remote_dev: 50cc1ce2829704a4fc96c4fb41709e029229f434
dashboard_remote_dev: 11d0c740341c6aad529e2b9ddb5da86be4f70d8e
production_supabase_ref: tgpdexoitemmpruepgyt
separate_demo_supabase_ref: tmqhncduzlavgqoyjcmn
---

# PlaySpot permanent agent handover

## Wishlist follow-notifications — draft feature, 9 December 2026

Branch `feat/wishlist-follow-notifications`, feature commit `d0a1dc8e`, based on
`origin/dev` @ `b5c101ec`. Draft PR only: **no merge, no push to `dev`/`main`, no
database contacted, no migration applied, no seed, no production access.**

- **Contract added (additive, unapplied):** `favorites.created_at` (nullable);
  `public.lounge_follow_preferences`; `public.wishlist_notification_events` (append-only
  ledger recording sent vs suppressed and why); `public.wishlist_booking_attributions`;
  `private.wishlist_dispatch(...)` as the single frequency/priority gate; four producers
  plus a 30-minute good-slot scanner on `pg_cron`; `AFTER INSERT` attribution trigger on
  `public.bookings`; RPCs `get_my_wishlist`, `get_my_follow_preferences`,
  `set_my_follow_type`, `set_my_follow_preferences`, `mute_my_lounge_notifications`.
  `is_allowed_notification_type()` gains `'wishlist'` (52 → 53 values, none dropped).
  Reuses the existing notifications row → guard → `pg_net` → FCM → realtime pipeline; no
  second notification system.
- **Verified locally:** `dart format --set-exit-if-changed` clean;
  `flutter analyze --no-pub --fatal-infos` **No issues found**; `flutter test`
  **867 passed, 4 skipped, 0 failed** (26 new tests under `test/unit/favorites/`).
  Statically checked: one `BEGIN`/`COMMIT` pair per migration file, balanced
  `$function$`/`$schedule$` tags.
- **Not verified — blocking:** the SQL has never executed. No apply, no `EXPLAIN`, no
  trigger fired, no push sent, no cron run. The Flutter tests use mocked repositories, so
  they prove the UI's contract with the repository, not RPC behaviour. The scanner's cost
  at real volume is unmeasured. Treat the whole migration set as unproven until review
  applies it in Phase 2.
- **Shared code touched, flagged for review:** `lounge_hero_header.dart` (photo gallery
  control moved below the toolbar — the new header actions overlapped it by ~40 px);
  `notification_settings_screen.dart` (now uses extracted `SettingsGroup` /
  `SettingsSwitchTile`, plus a wishlist entry placed last so it cannot push the
  permission warning off-screen); `notification_model.dart` (new `wishlist` type, matched
  exactly so it is not swallowed by the generic `offer`/`tournament` branches);
  `database_types.g.dart` (regenerated). Full rationale in `wishlist-study.md` §8.

## RC continuation checkpoint — 30 November–1 December 2026 (Antigravity)

Protected integration branch in both clones remains `codex/verified-integration-20261111`.
No hosted access, push, deployment, main merge, store action, or reset/recreation of existing labs occurred.
Pre-existing Dashboard dirty paths (`macos/Flutter/GeneratedPluginRegistrant.swift`, `test/features/bookings/failures/`) and all prior `20261112` delivery artifacts were preserved untouched.

### Source commits and new local artifacts
- Backend/Mobile source (`mobile`): `102baf150ca7ba8447943f8e9638e47afa93e5ec` — additive local-only migration `supabase/migrations/20261130150000_booking_financial_amounts_read_contract.sql` adding `private.booking_financial_amounts(uuid)` (revoked from `PUBLIC`, `anon`, `authenticated`) and merging `financial_amounts_confirmed`, `net_collected_minor`, `gross_collected_minor`, `total_refunded_minor`, and `balance_due_minor` into `get_lounge_bookings_page`, `get_all_bookings_admin`, and `get_live_bookings_with_items` without changing signatures, security contexts, branch guards, or grants.
- Dashboard source (`dashboard`): `e79fa15647393004f7a2054a985d7cc3430c0bea` — parses server-confirmed financial amounts on `Booking`/`BookingModel` (never inferring collected cash from `payment_status`, `status`, or `total_price`) and displays confirmed collected, refunded, and balance-due amounts (plus loading and `"Not confirmed"` fallbacks) across `SessionFinancialSummary`, `RoomOccupancyActiveSection`, and `BookingDetailsFinancialSummary`.
- New local Dashboard Web artifact (served on `127.0.0.1:51883` against isolated API `57121`): `D:/PlaySpotReleaseDelivery/20261130/rc-e2e/dashboard-financial-amounts/build/web` (`main.dart.js` SHA256 `DA89D419957B29435475D7949BD833BA784970D76AFF269B79FE444C43E01EC2`).
- Screenshots & evidence directory: `D:/PlaySpotReleaseDelivery/20261130/rc-e2e/screenshots/`.

### Checklist status & actual verified results
- **P0 — Local services & frozen artifacts: PASS (TESTED / VERIFIED LOCAL)**
  - Verified WSL registry `PlaySpotAcceptance20261030` BasePath `D:\PlaySpotIsolated20261030\wsl`, dedicated daemon ID `a5425fa1-5622-4997-8e86-a80a06cec53d`, root `/var/lib/playspot-docker`, all 9 containers up/healthy on both `playspot-full-rc-20261112-1` and `-2`, loopback relays listening strictly on `127.0.0.1:57021..57024` and `57121..57124`.
  - Verified frozen Mobile `51881` SHA256 `38703D531CE30788EE910856BE7AD6FD8626A17895C13E2C110D8674959DE7C1` (`Match=True`) and frozen Dashboard `51882` SHA256 `B24A3753D84900B71490166BED142B0127198B910A484D5D446DB3E600A93694` (`Match=True`), both with strict local CSP `connect-src 'self' http://127.0.0.1:57121 ws://127.0.0.1:57121`.
  - `node tooling/acceptance/verify-full-stack-state.mjs` PASS on both cycles (`256` FKs, `0` disabled triggers, `0` payment/shift mismatches, `0` occupied-without-active, `booking_rls: true`, `booking_published: true`, anon denied, wrong-branch `403 / 42501`, contract hashes identical across stacks 1 and 2).
- **P1 (#1) — One same-booking interactive money journey: BLOCKED**
  - On frozen Mobile `51881` (`127.0.0.1:57121`), authenticated synthetic customer `playspot.lab.customer.20261110@example.invalid` navigated to `PlaySpot Lab — Nasr City Branch`, selected available `Billiards Table 4`, received backend quote `90.00 EGP` (`create_booking_quote`, `calculate_reservation_deposit` no-deposit cash allowed), created hold `2c8bfef9-731e-44b3-ae6e-2f46a7d44675`, and clicked `Confirm & Send Booking Request (Cash)`.
  - `create_booking_from_hold_v2` returned HTTP `400` (`P0001`: `CUSTOMER_ACTIVE_SESSION_EXISTS: finish or cancel your active session before booking another room`) because this synthetic customer owns 3 seeded `in_progress` fixture bookings (`e1000000-...001`, `...003`, `...005`).
  - Per handover rule ("Honor existing occupancy; do not reset stale fixtures or terminate unrelated sessions to force it"), the rejection was preserved and not bypassed.
- **P1 (#2) — Amount-collected / amount-due presentation gap: IMPLEMENTED + TESTED (LOCAL)**
  - Applied `20261130150000_booking_financial_amounts_read_contract.sql` locally to stacks 1 & 2 and re-verified `verify-full-stack-state.mjs` PASS.
  - Verified ACL: `has_function_privilege('anon'|'authenticated', 'private.booking_financial_amounts(uuid)', 'EXECUTE')` = `false` for both.
  - Verified live rows on `57121`/`57122`: settled cash (`497263d4`: `4000/0`), unpaid (`11cb58ab`: `0/7000`), verified partial deposit (`e1000000-...0005`: `3000/7000`), and legacy unconfirmed paid without payment/movement rows (`e1000000-...0006`: `financial_amounts_confirmed: false`, `null/null`).
  - Rollback-only SQL verified partial refund (`net: 5000`, `refunded: 2000`, `due: 2000`), full refund (`net: 0`, `refunded: 7000`, `due: 0`), and running open-time (`net: 0`, `due: null`).
  - Dashboard `flutter test --no-pub test/features/bookings/financial_amounts_presentation_test.dart test/features/bookings/completed_booking_value_metric_test.dart` -> **7/7 PASS**; `flutter analyze --no-pub` on 7 touched files -> 0 errors/warnings (1 pre-existing style info in `booking_json_parser.dart:15`); touched files formatted (`dart format`).
  - Live Chrome render on `http://127.0.0.1:51883` (`08-dashboard-live-ops-en-dark.png`) confirmed `VIP PS5 Room 1` displays `Booking total: 100.00 EGP`, `Collected: 0.00 EGP`, `Amount due: 100.00 EGP`, and `Displayed completed bookings value` (`0 EGP`), and `Manage Session` on `PS5 Room 5` rendered `Collected: 30.00 EGP` and `Amount due: 70.00 EGP`.
- **P2 — Authenticated browser matrix & Visual Design Approval: BLOCKED**
  - Visual inspection of `07-dashboard-live-ops-after.png` and `08-dashboard-live-ops-en-dark.png` exposed pre-existing Dark-mode contrast defects in the Dashboard top bar (white user label on white top bar, dark text on dark green shift action buttons). Owner visual approval remains pending; full EN/AR Light/Dark matrix remains incomplete.
- **P2 — Android device acceptance: BLOCKED**
  - `D:\Android\Sdk\platform-tools\adb.exe devices -l` returned an empty list (no authorized device connected).
- **Verdicts:** `LOCAL FUNCTIONAL RC: BLOCKED` | `VISUAL DESIGN APPROVAL: BLOCKED` | `ANDROID ACCEPTANCE: BLOCKED` | `PRODUCTION RELEASE: HOLD`.
- **Smallest next action:** (1) Owner decides whether to authorize a fresh clean synthetic customer account (with 0 `in_progress` sessions) or explicitly authorize closing the 3 seeded overtime sessions in local stack `-2` to complete the same-booking customer→cashier→receipt E2E journey; (2) fix the observed Dashboard Dark-mode top-bar/shift-bar contrast defect and finish the EN/AR Light/Dark capture matrix for owner approval; (3) connect and authorize a physical Android device for `.local` APK testing if not deferred.

## Final local integration acceptance — verified continuation, 13 November 2026

## Required execution plan for the next engineer (30 November 2026)

Continue from the exact source/artifacts below. Read the detailed evidence in
`docs/audits/FINAL_LOCAL_INTEGRATION_20261113.md`; do not repeat already passing
full suites or rebuild/recover existing stacks without a concrete reason.
Do not turn an attempted action into a PASS. For every item, write PASS only when
its stated evidence exists; otherwise record BLOCKED with the exact cause and the
smallest next action. Preserve screenshots, SQL reports, logs, credentials and
unknown work. No Production/Hosted Staging, push, deployment, main, store, real
money, or auth/device security bypass.

### P0 — Resume local services and validate exact frozen artifacts

- Verify the existing dedicated WSL distribution storage path, daemon ID/root,
  named project containers, internal networks and actual loopback listeners. Resume
  only the already-owned daemon/relays if stopped. Never initialize/recreate/reset,
  prune, remove volumes, overwrite backups, or fall back to Docker Desktop.
- Confirm Mobile51881 and Dashboard51882 serve the recorded Web artifacts, and both
  CSP/config point only to isolated API57121. Compare served JS hashes to
  `frozen-artifacts-final.json`; inspect app identity and role without exposing keys.
- DONE means both apps load against the same synthetic stack and SHA/CSP checks
  pass. If infrastructure is stopped or tool/browser approval is unavailable,
  record BLOCKED and preserve storage; do not claim client E2E.

### P1 — Complete one same-booking interactive money journey

- Use the existing synthetic customer/owner/cashier accounts at the private path
  documented below. Perform ordinary sign-in and verified-profile rules. Create
  ONE currently eligible room-first booking (activity is optional), using an
  available room/time and backend quote. Record booking ID and quote from UI.
- Approve as authorized owner/cashier, verify the same booking appears in correct
  branch and room availability/active count changes. Start/manage/end via Dashboard;
  capture fixed-session and Open-Time clock evidence where eligible. Session end
  must leave it unpaid until separate canonical collection.
- Collect the server-authoritative amount through the UI once. Verify receipt,
  `payments`, `private.booking_money_movements`, `shift_payments`, booking totals
  and commission/reconciliation for THAT booking. Retry the identical logical
  operation only when the UI supports the same idempotency request safely; prove
  one movement, no duplicate. Never use a real payment or force old fixtures into
  an inconsistent state.
- DONE means a single booking ID is traceable from customer quote through approved
  booking, session completion, receipt and reconciled ledgers, with screenshots and
  read-only DB evidence. The previous 11cb58ab request is historical and is NOT
  proof of this full journey. The Open-Time `497263d4` scenario is separately
  proven through cashier UI + DB, not through Mobile customer creation.
- If denied by existing permission, verified-phone, shift or occupancy controls,
  preserve the rejection and report the precise blocker; do not bypass it.

### P1 — Close the amount-collected / amount-due presentation gap

- Trace authoritative net-collected and balance-due fields in the actual canonical
  booking read RPC, including refunds/reversals, discounts, deposits and partial
  cash. Determine whether the current Dashboard record truly returns those values.
- If fields exist, map and render them as distinct server values, including unknown
  and loading states. If absent, propose/test a coordinated additive local-only read
  contract with RLS, grants, branch scope and financial invariants. Never calculate
  collections from proof status, session status or quoted total. Verify before/after
  in map, Manage Session and receipt/history without changing collection writes.
- DONE means partial/deposit/full/refund cases reconcile across UI and ledgers and
  no unknown amount is presented as paid. Add focused local regression coverage.

### P2 — Finish authenticated browser acceptance and owner visual review

- Capture actual latest served revision in Arabic/English and Light/Dark for Mobile
  discovery, room details, quote, booking/history and Dashboard Live Operations,
  Bookings, Manage Session and Knowledge help/tour. Include source SHA, backend,
  role, locale, theme and viewport for each screenshot. Cover loading/error/empty,
  long names, branch switching and cashier/owner permission boundaries where safe.
- Verify a tour/help link opens the right topic and does not erase in-progress form
  state. Visual QA must inspect rendered screenshots, not AX text alone. DeepSeek's
  design remains unapproved: implement no redesign absent owner approval.
- DONE means manifest covers the agreed critical matrix, actual images are reviewed,
  operational defects are fixed/tested, and the owner explicitly accepts design.
  Otherwise Visual Approval remains BLOCKED.

### P2 — Android device acceptance

- Recheck `adb devices` for an owner-authorized connected device. If empty, request
  owner to connect/unlock/authorize it; do not alter ADB trust/security settings.
- Install only the clearly labelled `com.playspot.client.local` test build using
  the documented local connection path. Test auth, discovery, booking, session,
  payment-state display, offline/resume, safe insets and keyboard/RTL on device.
- DONE means device ID/OS/app build and actual screenshots/log outcomes are recorded.
  Local `.local` identity is not the Play release identity/AAB.

### P3 — Release blockers and final status

- Reconcile all nine skips against actual runner logs; retain Production-hardcoded
  suites OFF. Run targeted tests after fixes; rerun complete suites only at final
  combined gate. Record any format drift as existing until deliberately fixed.
- Production remains HOLD until an independently restorable real backup is verified,
  hosted compatibility/migration ledger and ordering are reviewed through an
  authorized route, financial/refund/deposit/shift contracts are approved, privacy
  and account deletion are ready, and distribution/signing/Play checks are complete.
  This work plan itself grants no hosted access or release permission.
- Each handover update must include actual date, source SHA, exact command/result,
  evidence link/path and status: IMPLEMENTED, TESTED, INTEGRATED, DEPLOYED or
  ACCEPTED. Explicitly list incomplete items. Overall RC is DONE only when P0/P1
  pass, visual approval is recorded, Android acceptance is complete or explicitly
  deferred by owner, and no known release-blocking defect remains. Otherwise keep
  LOCAL FUNCTIONAL RC BLOCKED and PRODUCTION HOLD.

### Safe synthetic access and run locations

Mobile: `http://127.0.0.1:51881/`; Dashboard:
`http://127.0.0.1:51882/login`; backend is isolated loopback57121. Existing synthetic
owner/cashier/customer credentials are in
`D:/PlaySpotReleaseSecrets/rc-full-stack-20261113-accounts/LOCAL-RC-TEST-ACCOUNTS.txt`.
Never paste passwords into chat/logs/Git. Local RC data only.

### Last verified checkpoint (do not reinterpret as completion)

Current protected integration branch in both repositories remains
`codex/verified-integration-20261111`. Backend/Mobile source
7f8e12c4dc5402b94f4cf12959700aabc21aca8f; Mobile runtime artifact d1816404;
Dashboard source 5b38868700ad9f10fba4ccd71794c2cc0218d342. No remote changes.
Preserved Dashboard generated macOS edit and untracked failure images, original
dirty worktrees, frozen RCs, all dumps and old environments. Historical checkpoints
below are retained, not assertions about current runtime acceptance.

Two independently restored FULL Supabase stacks PASS real Auth/PostgREST/Storage/
Realtime/canonical financial API acceptance (57021 and57121). Original damaged
archive recovery remains FAILED; the restored archive is the reconciled SYNTHETIC
baseline, not a verified real-data or Production recovery backup. Both independent
post-restart integrity checks PASS256FKs, zero checked ledger/shift discrepancies,
booking RLS/publication and anon/foreign-branch denials. Evidence and exact scope:
[final local acceptance](audits/FINAL_LOCAL_INTEGRATION_20261113.md).

Confirmed release blockers corrected locally:
- Mobile d823929c operational midnight date; d1816404 closing-minute slot boundaries.
- Dashboard44b33def branch-scoped Open Time policy;89206129 preserves that policy
  in LoungeCacheHelper and versions lossy cache keys.
- Backend3e8ecb04 adds ONLY bookings to existing realtime publication through
  20261112160000;7f8e12c4 removes nonexistent lounges.updated_at assignment in the
  existing owner policy RPC through20261112203000. Signature/security/grants retained;
  owner/foreign-branch/disabled/anonymous/bounds tests16PASS. Only NEW local stacks
  changed. The authorized synthetic owner enabled Open Time in cycle2 through RPC,
  preserving rounding15/minimum30/maximum360; no client bypass.
- Dashboard5b388687 labels the loaded completed-booking sum as booking VALUE,
  not shift REVENUE: genuine UI showed40EGP while the session was still unpaid.
  No prices, ledger rules, permissions or collection logic changed. EN/AR2PASS;
  touched analysis0issues. New releaseWeb build PASS179.8s, not yet browser-rendered.

Genuine authenticated browser evidence on the integrated full2 backend57121:
Mobile customer completed profile normally, reached Home/room/quote70EGP, sent a
room-first cash booking request11cb58ab, and Dashboard approved it unpaid. This same
booking has NOT completed the entire UI start/end/collection journey. A separate
earlier API-probe70EGP booking was ended/collected through UI. On latest rendered
Dashboard89206129 the cashier started Open Time on PC2; active count3→4 and elapsed
time increased. UI End and Calculate returned room available/count3, booking497263d4
completed/unpaid40EGP. Separate cash confirmation changed it to paid; read-only DB
evidence confirms exactly one4000minor movement, payment40 and matching shift40,
also retained after daemon restart. UI cash replay was NOT re-exercised; API replay
passed in both independent cycles. Actual AR/Dark screenshots show elapsed and
ended/unpaid states; do not claim the later paid state has a new screenshot.

Final full suites: Mobile729PASS/4SKIP; Dashboard1470PASS/6SKIP at89206129, followed
by2PASS for the small financial-label fix at5b388687. No golden references changed.
Full analysis: Mobile0errors/warnings+3style infos; Dashboard0errors/warnings+1style
info. The label change's touched analysis0issues. Both Web builds PASS; exact source,
hashes and paths in report. Browser tooling was REMOVED during continued acceptance;
no alternate unapproved automation used, no new same-booking UI E2E completion
claimed. Full-service helpers/SQL/financial evidence are not visual acceptance.
ADB devices returned an EMPTY list on13November; no Android security/trust changes.

Manual login preparation: old Desktop account file did NOT match the restored
cycle2 synthetic credentials; it was preserved unchanged. Wrote existing owner/
cashier/customer credentials (no account creation/reset) to a NEW NTFS-protected
local directory outside Git/OneDrive:
`D:/PlaySpotReleaseSecrets/rc-full-stack-20261113-accounts/LOCAL-RC-TEST-ACCOUNTS.txt`.
Only current Windows user/System/Administrators have inherited file access. No keys
or passwords printed. Use Mobile51881, Dashboard51882, backend57121, not old URLs.
Whole-tree no-write format checks report pre-existing drift Mobile7files/Dashboard10;
touched files are formatted, no unrelated mass formatting performed.

Verdicts: LOCAL FUNCTIONAL RC BLOCKED (same-booking UI journey + financial amount
presentation still unknown in live map/manage summary); VISUAL DESIGN APPROVAL
BLOCKED (owner unapproved, final Light/Dark EN/AR matrix incomplete); ANDROID
ACCEPTANCE BLOCKED (no device); PRODUCTION RELEASE HOLD (real restorable backup,
hosted compatibility/migration reconciliation, distribution/privacy/Play gates).
Exact next action: restore approved browser capability or owner-driven manual
acceptance using51881/51882 on57121, complete ONE fresh customer booking through
cashier lifecycle/receipt, verify canonical totals in its read contract, then finish
Light/Dark EN/AR and Knowledge contextual-help/tour acceptance. Do not bypass phone,
shift/branch/room conflicts, silently reset fixtures, merge DeepSeek visuals or
re-run already successful single-use fixtures. No hosted access/push/deployment.

### Earlier working checkpoint (retained, superseded above)

New independent full Supabase stacks playspot-full-rc-20261112-1 (57021..57024)
and -2 (57121..57124) restored the pinned DERIVED synthetic baseline. Original
damaged dump untouched, still FAILED original recovery. Dedicated daemon/disk
identity unchanged, NEW internal networks/volumes, actual loopback relay bindings,
no hosted access/migrations. Auth/API/Storage/Realtime were tested on both: five
roles, room-first quotation/booking, canonical session/collection and replay, real
proof PNG upload/download, and real Postgres-change in_progress/completed events.
Initial service probes exposed missing publication and one missed first event after
hot configuration; final corrected probes PASS on both, initial failures retained.
New startup applies the reviewed publication change BEFORE starting consumers.

Backend3e8ecb04 adds unique forward-only20261112160000_bookings_realtime_publication:
adds ONLY public.bookings to existing Supabase publication, requires RLS enabled,
does not change SELECT policies/grants. Applied ONLY to the two NEW test stacks.
Exhaustive256FKs per stack, enabled triggers, payment/movement/shift reconciliation,
zero occupied-without-active, anon bookings denied, cashier/customer wrong-branch
403/42501, three timing RPC signatures/ACL/body hashes match across both stacks.
Evidence D:/PlaySpotReleaseDelivery/20261112/full-stack, integrity.json.

Mobile0124a56c / Dashboard1d6fbc00 explicitly allow ONLY additional loopback57021/57121
for local opt-in, preserving public-key and hosted protections. Real browser now
works: previous51773 had no listening server. Frozen builds on51871/51872 share57121.
Customer signed in and completed profile through UI; no auth/phone guard bypass or
admin profile edit. Real room-first70EGP cash request11cb58ab-65cb-4ad1-a884-5fb003b48356
submitted in Mobile and approved from Dashboard, remained unpaid. Earlier test
session e7d67fcd was ended and separately collected70 from actual Dashboard UI.
Exact receipt/ledger reconciliation and remaining journey acceptance continue.

Confirmed UI blockers fixed with tests: Mobiled823929c makes slot rendering use
existing OperationalSlotClock, preventing past midnight from being shown as tomorrow
for a midnight-opening venue; focused8PASS. Dashboard44b33def reads Open Time policy
from operational branch instead of profile home lounge; disabled/stale branch cases
tested, targeted18PASS. Final Web builds/full regressions and actual post-fix captures
are being collected. Do not mark this active checkpoint complete prematurely.

Original9 skips: Mobile3 require explicit local fixtures/config; Dashboard4 require
explicit financial/activity fixtures/stage and2 legacy opt-in tests target Production
and MUST remain off here. New full-service test defaults skipped without explicit
fresh local target, but was explicitly executed and passed on each new stack.
DeepSeek visual revisions remain read-only/unapproved/unmerged. Android and
Production/public release HOLD. Next finish the same actual UI booking/session
journey, verify revised controls/rendering and record final source/artifact hashes.

## Interrupted Lab recovery and RC continuation — 12 November 2026

Recovered exact protected clones at Mobile/backend c076add5 and Dashboard61afdbcc;
preserved pending changes and Antigravity51c95a6 untracked recovery work. Recovery
copies/patches in D:/PlaySpotReleaseDelivery/20261112/recovery. Current implementation:
Mobile3abc7d7a (localized appearance through AppText), acceptance helpers52740eb0,
Dashboard24a46a93 (positive labeled overtime regression), Lab5d9e5e3 (retire unsafe
reset before I/O, require NEW fixture runtime). All commits local; original dirty
worktrees, generated macOS edit, screenshots, dumps and Knowledge v2 preserved.

Untouched original full dump remains NOT RESTORABLE: independent single-transaction
restore reproduced orphan room_status_audit booking FK failure. Derived Antigravity
baseline restores, but reconstructs3 synthetic missing bookings and supplies
historical amounts/snapshots; this is NOT original-data recovery or a real-data
repair method. Both immutable archives/hash/provenance documented in
[recovery evidence](audits/LAB_RECOVERY_RC_20261112.md).

Safe DATABASE replacement uses NEW networkless containers and NEW volumes, never
deletes prior history, verifies daemon/storage/hash, rejects existing runtime/storage.
Two restore→authenticated cashier SQL workflow→fresh replacement cycles PASS:
all256FKs including managed schemas, enabled triggers, exact90EGP receipt replay,
one movement/payment/shift entry, unchanged booking pricing snapshot. Third runtime
clean. Database fixture replacement does not repoint full Supabase services/clients.

Real restored-stack Auth/PostgREST journey on127.0.0.1:56921 PASS:5roles,2branches,
room-first70EGP quote/booking without activity, session start/end remaining unpaid,
OpenTime completion, closed-shift/role denials, proof distinct from verified30EGP
partial deposit, cash90EGP and idempotent retries. Independent ledger reconciliation
PASS on56822 AND56922. Three timer RPC definitions/signatures/ACL/security contexts
match source/restored; unauthorized cashier/customer branch reads403/42501.

Daemon/relays stopped during late verification; resumed ONLY documented owned
daemon after registry storage identity check, sameID/root, no initialization/reset.
Post-restart application integrity verifier PASS223FKs, zero orphans/disabled
triggers/checked ledger mismatches;30bookings/38audit/17movements/10payments/11shift
entries. Repeat read-only timing/permission/reconciliation PASS. Persistent runtime
session ownership and full-stack replacement acceptance remain explicit limitations.

Fresh full Flutter suites PASS: Mobile726/3skip, Dashboard1464/6skip. Focused4theme+
11equipment PASS. Mobile full analysis0issues190.3s; Dashboard touched-test analysis
0issues33.6s. No golden references updated. Mobile releaseWeb PASS259.8s, local56821
public anon config outsideGit; frozen artifact D:/PlaySpotReleaseDelivery/20261112/
mobile-theme-verified/web (hash in evidence). Dashboard runtime source unchanged,
previous accepted timer artifact/source86718abc retained; backend610b784f ancestor.

IAB failed to attach and exposed no tabs: NO NEW interactive UI/screenshots claimed.
Prior AR/EN captures retained for their dated fixture/source. DeepSeek read-only
Mobile8c2d2fd6 / Dashboard7d0e9502 NOT integrated pending owner design approval.
Physical Android/public AAB/hosted compatibility/real backup/Play gates remain HOLD.
Next: complete full-stack replacement automation without touching existing Labs,
then owner/cashier/customer interactive acceptance using explicitly selected frozen
source/backend. No Production/Staging access, push, main change, deployment or store
action occurred. Backend/database evidence is not visual or hosted acceptance.

This is the ONE canonical living handover for every engineering agent. Its historical
filename is retained to preserve links and history. Read this current section, then
the evidence relevant to the task; inspect actual affected Git state. After EVERY
task update this section/task record proportionally, including exact next action.
Both repositories' AGENTS.md link here. Do not replace this with a generic summary
or infer current deployment facts from the historical checkpoints below.

## P1 timers locally corrected — 11 November 2026

Backend610b784f and Dashboard86718abc implement and verify the complete paginated,
live and realtime timing contract. Final authenticated AR/EN screenshots confirm
fixed remaining countdown and increasing Open Time elapsed, with pending final
billing retained. Focused14Dart PASS and actual authorized/denied local RPC checks
passed. Web build93.4s PASS; analysis0errors/0warnings,1style info.
See docs/audits/SESSION_TIMER_CONTRACT_20261111.md and the exact artifact/gallery in
D:/PlaySpotReleaseDelivery/20261111/timer-fix. Both new forward-only migrations
applied ONLY locally; grants/security metadata and booking rows preserved by SQL
projection changes. Imported synthetic timing was repaired once, including an empty
seed snapshot populated by normal triggers with unchanged agreed100 total and80
Open Time rate. Existing nonempty snapshots are protected from fixture refresh.

The initial page-only change failed actual browser acceptance because live watching
uses get_all_bookings_admin. That route and get_live_bookings_with_items were then
corrected as well and tested. This supersedes the earlier open P1 timing item below.
All original dirty worktrees, release artifacts and Bridge remain preserved.
Next resume broader theme/operations acceptance. Production/public release HOLD.

## Verified agent integration — 11 November 2026

Active new independent clones D:/PlaySpotWork/integration-20261111/mobile and
/dashboard, branch codex/verified-integration-20261111. Original dirty worktrees
remain intact. Verified recovery snapshots in D:/PlaySpotReleaseDelivery/20261111/
codex-recovery. Independent Git common-dir is .git in each new clone; push disabled.

Source commits Mobileee24358d4b96473860f2ae3175521d22335b63bc and Dashboard
649a53ec179797f90c84831af0f13d91e17dd624 integrate reviewed DeepSeek changes and
Antigravity knowledge source with explicit overlap resolution. Full report in
[agent integration evidence](audits/AGENT_INTEGRATION_20261111.md).

Fresh local Auth succeeds for all5 Lab roles. Owned9-service internal network and
loopback56821..56824 verified. Lab starter hung at relay detection; direct existing
Python relay resumed. No reset/seed/migration/financial write executed. Public
rooms read across branches does not establish operational authorization bypass.

Independent baseline42PASS/26FAIL reproduces reported failing test files.
Corrected authenticated fixture setup and obsolete hold mocks without weakening
production permissions. Combined focused85PASS, plus running-session-count1PASS;
Mobile20PASS. Dashboard analysis clean28.3s; Mobile final clean13.1s after correcting
duplicate dev dependency. Final full-suite/build outcomes below are authoritative.

Actual integrated OWNER browser accepted dashboard/live/manual help/tour in DarkEN.
Manual help overlay preserves typed customer name after close. Captures in
D:/PlaySpotFilmCapture/integration-20261111. Build121.2s preceded session count fix;
that distinction is explicitly retained in the evidence. No Android acceptance.

Confirmed P1 follow-up: local get_lounge_bookings_page data lacks is_open_time,
open_time_started_at, closed timestamp and pricing snapshot. Actual Open Time room
renders fixed expired timer and zero total. Trace reviewed forward-only response
alignment, validate client compatibility locally, then recapture. No speculative
client inference or financial writer changes. Upcoming reservations also inflated
Live Operations Active Sessions; source649a53ec fixes count with focused regression.

Light operations, top-bar clipping, remaining workflows/branches/roles and Mobile
booking LightMode require acceptance. Tours are in-page guidance with unbound live
anchors. Agent package claims remain distinct from new integrated acceptance.
Production/public release HOLD; no hosted access/push/deploy/main/store or Bridge work.

## Exact interrupted checkpoint closed — 10 November 2026 (local only)

This section supersedes pending claims in the historical 9 November entries below.
Actual repositories inspected clean before work, including top-level/git-dir/common-dir,
branch, HEAD and staged/unstaged/untracked status. No lost pending code found:
- Mobile/backend worktree D:/PlaySpotWork/mobile-core-consolidation-20261103,
  codex/core-release-consolidation-20261103, initial453d75f1282c2c8b7ab3c74c8279a79e2eeba77d.
  Mobile runtimeb079a28c, backendd98d6eab9992bf1ed646f59ddf11ab16eddce47b unchanged.
- Dashboard D:/PlaySpotWork/dashboard-branch-isolation-20261103,
  codex/branch-context-isolation-20261103, initial47f1817b24b59b120475abcd995eadf76abd320e.
  New docs-onlyf16d21fa records fresh cashier acceptance. Runtime6ff8dd2a retainsfc23eb53.
- Independent Bridge C:/Users/salah/OneDrive/Documents/deepseek-harness/default-workspace/
  isolation/playspot-bridge-ws, codex/m55-security-acceptance-20261109.
  Runtime628917c4c511e5cd00496dcc7c9259066fa8feb5; frozen review docs commit
  24fd3c31f0e8cf0ad32c4f34031f7b84a0138d09. Its own .git/common-dir remain independent.
  No new runtime change required; previously recovered DeepSeek files remain preserved
  in D:/PlaySpotReleaseDelivery/20261109/bridge-pending-m55-preserved.

### Bridge restart/recovery and M5.5 actual acceptance

Resumed the SAME protected SQLite directory at
D:/PlaySpotIsolated20261030/bridge-m55-20261109/server, no import/reset/rebuild.
Fresh restart-check preserved2 device identities, assignment revisions,20 audit
records and1 exact executed/deviceReported command. Separate Agent resumed with
its existing journal, heartbeat Online in actual browser; previous warning count1,
resumed warning count0: no duplicate execution. Prior stop/server_unavailable and
login invalidation evidence retained. Test is ConsoleWarningSink simulation only.

Actual Arabic browser revoked first device; old device credential poll403device_revoked,
Agent denial and disabled Live Ops action verified. Agent then stopped, journal
preserved; do NOT silently re-enroll it. Existing separate browser operator revocation
401operator_revoked evidence reused, not conflated with restart token expiration.
Foreign synthetic owner saw no previous devices/session and onboarding attempt
was denied out_of_branch_scope. Assignment/reassignment/second-gaming-device denial
and empty-first-device onboarding evidence reused, not recreated.

Browser ticket generation/cancel PASS; two separately API-issued tickets consumed
once and rejected on replay. Consumption of the SAME browser-generated ticket is
NOT VERIFIED because automation cannot retrieve its SelectableText/clipboard code.
Manual installer handoff remains a precise acceptance gate. No browser-only claim.

Bundled Tajawal font correction628917c now ACTUALLY rendered and inspected in
English and Arabic at1280x800, including recovered Live Ops and revocation.
Captures D:/PlaySpotFilmCapture/M55-20261110/bridge-*.png, shared with owner.
Earlier blank-text screenshot remains failure evidence, not an accepted capture.
Narrow prototype header/sidebar clipping is a P2 follow-up; no all-widths claim.
Explicit Refresh updates heartbeat; no automatic realtime state guarantee invented.

Fresh final checks: playspot_bridge `dart test`88/88 PASS17s; `dart analyze`no issues.
bridge_dashboard_demo `flutter test --no-pub`22/22 PASS3s (whole suite, not22browser
or session-only tests); `flutter analyze --no-pub`no issues39.7s.
Recovered successful exact-source Web build PASS285.5s, --release --no-pub
--no-web-resources-cdn; not rerun because runtime unchanged. CupertinoIcons font
warning retained, actual rendered Material icons/text inspected. No CI claim.

Frozen review package D:/PlaySpotReleaseDelivery/20261110/bridge-m55-review-24fd3c3
contains source ZIP, complete verified Git bundle,8 dependency-ordered binary patches,
Web artifact, sanitized JSON, tests/build logs, inspected screenshots and SHA256 manifest.
No live SQLite DB, passwords, tokens or device credentials packaged.
Web main.dart.js SHA2569ccf6fcdefaf1ecf6cf87abdb041a8f44cc688673fad474502aadcbacf659703.
Runtime API127.0.0.1:8797 and UI127.0.0.1:8090 return200 after final test restart;
HTTP TEST ONLY. Revoked Agent remains stopped. Existing runtime scripts stay private.

M5.5 is a local SIMULATED review candidate with the explicit manual/transport gates
above. No real hardware or core integration. Integration remains DESIGN ONLY in
this repo docs/architecture/BRIDGE_LIVE_OPERATIONS_INTEGRATION_20261109.md:
real Dashboard -> Live Operations -> Manage Session for operational controls;
Device Management for enroll/assign/revoke. Separate security review and explicit
approval required before integrating; signed canonical session authority/permissions,
HTTPS/expiry/key rotation and failure isolation are still gates. Bridge never owns
bookings, sessions, money or collections and must not block the first core release.

### Core independent acceptance / remaining first-release gates

Resumed ONLY existing isolated WSL daemon, same distroPlaySpotAcceptance20261030,
storageD:/PlaySpotIsolated20261030/wsl, daemonIDa5425fa1-5622-4997-8e86-a80a06cec53d,
data-root/var/lib/playspot-docker. Existing loopback relay resumed, not a new engine
or reset. tooling/dev-stack/verify.ps1 PASS9 owned services/network/bindings.
No Edge policy retry, migration/seed/account/permission changes or hosted connection.

Actual real Dashboard6ff8dd2a at127.0.0.1:51780, API56821, existing synthetic cashier:
help visible,9 operational articles; owner-only setup/pricing/employee-permission
articles absent. Expanded receipt guidance visually inspected ArabicRTL/EnglishLTR,
including own shift/canonical receipt/lost-response reuse. Capturescore-cashier-
knowledge-ar/en-6ff8dd2a.png in same20261110 evidence directory. Owner contextual
link/search acceptance already verified. Catalog has12 bilingual articles across
8 topics, not12topic categories. No new collection performed. Focused5 tests,
analysis/full format and567.2s core Web build reused unchanged; no financial reruns.
Dashboard docs/qa/2026-11-09-knowledge-catalog.md records fresh resultf16d21fa.

Preservedfc23eb53 core Live Operations acceptance: manual booking immediately
occupies room and updates Active Sessions without refresh, branch guarded,
ZERO fabricated payment/movement/shift receipt. Existing successful synthetic cash
receipt evidence remains unchanged; never recollect the already paid fixtures.
Original frozen RC, source/screenshot/APK assets and dirty original worktrees intact.

Fresh D:/Android/Sdk/platform-tools/adb.exe devices -l: NO devices. Android
interactive acceptance BLOCKED, no trust bypass/AVD security modification.
Existing local-signed APK D:/PlaySpotReleaseDelivery/20261109/
core-mobile-e52c9c87-local-signed/PlaySpot-e52c9c87-LOCAL-ONLY.apk remains unchanged;
com.playspot.client.local is NOT a Google Play/public release. Prior358.3s build
and signing evidence reused, not rerun or relabelled as current device acceptance.

Next exact actions: owner exposes/authorizes a local Android device/emulator through
normal ADB prompt, then verify explicit56821 host connectivity, install preserved
LOCAL APK and execute remaining real customer discovery/booking/history acceptance.
Manual same-browser Bridge ticket consumption remains independent optional gate.
No Production/Hosted Staging access even read-only, push/deploy/main/store upload,
real money or hardware performed. Public RC/Production remains HOLD for actual
Android acceptance, independently isolated network test backend and established-ID
AAB, privacy/account deletion gates, verified restorable backup and independent
hosted schema/function/migration compatibility. Do not infer any of those from
local test success. No new broad audit or feature development authorized here.

## Current project snapshot — 3 November 2026 (Africa/Cairo)

### Active owner assignment — core consolidation, audit triage and Room-First

9 November Bridge628917c checkpoint: real browser actions assigned first device,
denied second gaming device same room, unassigned/reassigned (revision1→2→3→4),
and sent one session-scoped safe warning to separate ConsoleWarningSink Agent CLI.
API/journal executed/deviceReported is simulated, NOT physical verification.
Real HTTP denied6 authorization/context cases; foreign branch rooms/devices0.
Browser-disabled synthetic cashier's existing token returned401operator_revoked.
Own-server stop showed server_unavailable; verified-ready restart preserved2devices,
20 audit events and1 executed command; old operator session returned to login.
First readiness probe ECONNREFUSED retained, subsequent actual restart-check PASS.

Visual acceptance NOT complete:3fd3a03 screenshot had blank text under blocked
external font fallback.628917c bundles existing licensed Tajawal(AR+Latin), no new
dependency/CSP weakening.22 UI tests PASS25s, targeted analysis clean21.3s; Web
build and corrected visual acceptance pending. Browser ticket generation/cancel
verified; automation clipboard/SelectableText retrieval unavailable. Two separate
API-issued tickets consumed once and replay denied; do not label them browser-ticket
consumption. Bridge docs23 records exact distinctions and Agent native-hook conflict
workaround. No core integration, hosted access, hardware or remote mutation.

9 November completed knowledge acceptance: Dashboard6ff8dd2a bundled Web release
PASS567.2s. Actual local OWNER browser51780 navigates from Live Operations help
to /lounge-admin/knowledge?topic=sessions; English `server receipt` search and
Arabic `إيصال` search render relevant guidance in LTR/RTL. Both screenshots saved
and Arabic capture shared with owner. Five focused tests, analysis and format
remain verified unchanged. Cashier role filtering is unit/widget tested, not yet
authenticated cashier browser acceptance. Details in Dashboard knowledge QA doc.
Artifactcore-dashboard-6ff8dd2a-bundled-local-assets has JS SHA256
895bb592822857a1d3d06ea8e415eb6633758e5a35e80ac3184cd221a141363e.

Bridge2836099 fixes real-browser empty-device onboarding and auth/refresh generation
fencing;21 UI tests PASS, analysis clean, bundled Web release PASS253.8s. Actual
browser now logs in and generates a ticket. Consumption/agent/assignment acceptance
still in progress; no completion claim. New protected synthetic cashier(lounge_a)
and foreign owner(lounge_b) added ONLY to new isolated Bridge registry after stopping
its verified own process; original registry preserved, SQLite history retained.
No permissions in core changed. Integration specification in
docs/architecture/BRIDGE_LIVE_OPERATIONS_INTEGRATION_20261109.md identifies actual
drawer/action insertion points, signed-authority requirements and OFF-by-default
failure isolation. DESIGN ONLY, no Bridge code copied into core. All release HOLDs
and Android unauthorized-device gate remain.

9 November verified next stage: Dashboardfc23eb53 ACTUAL owner browser create
LOCAL LIVE KPI ACCEPTANCE 20261109 updated KPI2→3, feed2→3 and occupancy2→3/45
without Refresh/logout/navigation. Read-only isolated DB marker check confirms
booking14a852b8-76cb-4c2f-b341-aa94051ea957 in_progress/unpaid100 and ZERO payments,
movements, shift entries and receipts. Screenshotfc23-owner-live-kpi-3-without-
refresh-20261109.jpg; reportlive-kpi-db-20261109.json in P1 evidence directory.
Cashier denial below is legitimate current fixture access: read-only authenticated
get_my_permissions confirms bookings.manage/bookings_manage=false, no create
grant. No permissions changed. Live Operations still offers New Booking then
form denies: record as UX affordance follow-up, not backend authorization bypass.
Owner actual path remained authorized and financial guards intact.

Dashboard6ff8dd2a adds real authenticated-shell Knowledge & guidance route/sidebar
and contextual help,12 localized articles, role-relevant configuration/operations,
multi-word search/topic filters/empty/clear.5 focused tests PASS,8-target analysis
clean46.4s, full format1163/0. Web build/browser acceptance PENDING at checkpoint.
No Bridge behavior integrated into core. Bridge local commits5932d07 (mandatory
assignment revision) and4ac929e (recovered/tested M5.5 session UI) preserve all
DeepSeek files;88 server tests/16 UI tests PASS, both analyses clean, Web156.6s
PASS. New isolated SQLite runtime D:/PlaySpotIsolated20261030/bridge-m55-20261109,
API8797/UI8090 loopback; HTTP explicitly TEST ONLY, no certificate/trust changes.
No browser enrollment/agent/physical acceptance claimed yet. All release HOLDs
and original/frozen recovery assets remain intact.

9 November continued ownership checkpoint (local only): Bridge1c7c4d7 adds
SQLite lifetime OS writer exclusion. Six SQLite tests include actual second
process denial, reopen and killed-process recovery. With the additional explicit
assignment-revision API guard, current full Bridge suite88 PASS; analysis clean.
Recovered M5.5 UI now compiles,16 widget tests PASS (7 existing+9 Live Operations),
UI analysis clean. Tests cover AR/EN420px, scope/permission/revocation/capability,
captured session revision, out-of-order room responses and same-key lost-ACK retry.
These are UNIT/HTTP/PROCESS tests, not M5.5 browser/physical acceptance. Prototype
still independent; core knowledge catalog implementation underway, not accepted.

Dashboardfc23eb53 bundled-assets release build PASS402.1s, preserved separately
at D:/PlaySpotReleaseDelivery/20261109/core-dashboard-fc23eb53-bundled-local-assets,
loopback51779. Compiled public key/target verified56821; service-role/known hosted
refs absent. JS SHA256274a9e46ba8eca6e1d6a1dde69d40c79e1fa9821e2c0ff4ec3f164c970400781.
First191.9s build used CDN CanvasKit and was blocked by local CSP; preserved as a
failed rendering candidate, not accepted. Corrected bundled artifact renders the
real authenticated Dashboard with2 sessions/2 occupied. New cashier manual form
denied creation before submission even after branch selection: no new booking or
payment; screenshotfc23-manual-permission-guard-20261109.jpg. Investigate actual
permission/context identity before claiming post-create KPI browser acceptance.
Do not weaken the guard or recollect either previous paid acceptance booking.

Android release APK PASS358.3s at sourcee52c9c87 (runtime unchangedb079a28c):
D:/PlaySpotReleaseDelivery/20261109/core-mobile-e52c9c87-local-signed/
PlaySpot-e52c9c87-LOCAL-ONLY.apk. SHA256
4202c116cb56d05caf73aebe474c445ad8983245c7cd11a355cd8ac4a96423da.
aapt:com.playspot.client.local,1.0.0+1,min24,target36,not debuggable.
apksigner verifies release upload certificate SHA256
f3092ce67a6e3102eabe68c9ba9271789f88c5ef92b92b4a45ea142d7cd85b83.
Existing keystore/protected backup hashes match; no key regenerated or disclosed.
Pixel_10a started without wiping/snapshot save; emulator-5554 remains ADB
unauthorized. No install/reverse performed. CUA emulator capture also blocked by
window bounds. ANDROID INTERACTIVE BLOCKED; no claim of device acceptance/AAB.
Frozen RC, original dirty worktrees, all recovery assets preserved. Production HOLD.

9 November next bounded source stage: Dashboard fc23eb53 refreshes the existing
DashboardCubit active-session watch after successful manual create, using the
same captured branch/actor guard as room/stat refresh. The live feed previously
merged the newly confirmed BookingCubit row, while KPI preferred an older separate
live snapshot: now explicitly refetch that authoritative snapshot; do not replace
empty server results with arbitrary cached rows. AR/EN manual success/error/
denied/stale/late and KPI regressions13 PASS;2-item analysis no issues99.7s.
New Web build/browser count retest pending. Existing1fa artifact remains preserved.

Bridge security checkpoint87a95e2 on codex/m55-security-acceptance-20261109:
session sync checks branch/manage permission/current room ownership; commands
retain captured session intent instead of current-session fallback; history/audit
reads tenant scoped; equal-revision changed intent rejected; multi-branch operator
disable requires ALL target scopes.85/85 actual Dart tests PASS, analysis clean.
Review details docs/23-codex-takeover-security.md in independent Bridge root.
Remaining pending M5.5 UI preserved, not yet compiling or accepted. SQLite writer
ownership, UI/agent/browser verification and core knowledge catalog remain open.
Local upload signing key+protected backup match verified; restored ONLY ignored
android/key.properties with restricted ACL. No key regenerated, no credential
printed/committed. New local-only signed release APK build IN PROGRESS, not PASS.

9 November ownership recovery: original core worktrees are clean at Mobile
99d409b2 and Dashboard1fa291e4; Git metadata matches the registered separate
worktrees. Original dirty D:/playspot_V2 and frozen RC remain untouched.
Completed interrupted Checkpoint B browser test on preserved Dashboard1fa291e4:
cashier A created LOCAL ROOM REFRESH ACCEPTANCE 20261109 through real dialog;
PC4 changed Available→Occupied and occupancy1/45→2/45 without Refresh, logout or
navigation. Source uses confirmed-create room force refresh and stats read;
17 focused tests PASS,2-item analysis clean, Web build172.1s, full format1159/0
are preserved evidence from5November (not rerun or relabelled as new tests).
Screenshot room-refresh-1fa291e4-20261109.jpg and read-only DB report under
D:/PlaySpotFilmCapture/P1-branch-20261103. No collection submitted this stage.
Active Sessions KPI still displayed1 while its feed showed2: confirmed remaining
consistency defect, not accepted. No claim of websocket/RLS root cause yet.
The completed AR Mobile400x900 missing-destination capture from5November shows
the explanatory warning and disabled Submit proof; no proof/booking was submitted.
Screenshot mobile-ar-missing-destination-disabled-b079a28c-400x900-20261105.jpg.

Bridge takeover: independent root C:/Users/salah/OneDrive/Documents/deepseek-harness/
default-workspace/isolation/playspot-bridge-ws, master f81f7cfcee3e30f2f2c32c46bb8969af01bfbdfb;
git-dir=common-dir=.git inside that root, clean index,4 modified tracked files
and2 new M5.5 files. Preserved all6 pending files+hash manifest+binary tracked
patch OUTSIDE Git in D:/PlaySpotReleaseDelivery/20261109/bridge-pending-m55-preserved.
Connectivity fsck exits0 in all3 repositories; dangling recovery objects retained.
Independently reran actual current Bridge dart test:81/81 PASS and dart analyze:
no issues. Not evidence of full M5.5 browser/security acceptance. Review confirmed
operator session sync lacks actor branch/permission checks and command-history/
audit endpoints lack tenant filtering; fix before extending prototype. Bridge
remains entirely independent, simulated, no core integration/hardware actions.
All hosted access/push/deploy/main/Play restrictions remain, Production HOLD.
Next: fix confirmed Bridge authorization boundaries with negative HTTP tests,
then complete isolated M5.5 and real Dashboard knowledge catalog; core KPI/native
acceptance remain explicit gates. No broad feature restart.

5 November FINAL CASH COLLECTION continuation: independently rechecked clean
original worktrees Mobile b686005164d2b60991eda2e695c3f08828414ff5 and Dashboard
24e787301b40aef149110b0763d2674c182b36fb. Gemini's copied main.dart.js hashes match
original built Dashboard d4797aa737be03ca754c1a03e57e20253f721c6146d4b10e322c44425c500fbe
and Mobile b079a28c 91a52108aa1fadbbc4e504245619155600519f13d04c32b5470950a0f4a01c2a.
No runtime Mobile-source difference b079a28c..b6860051 (docs/backend/tests only):
do not rebuild unchanged Mobile merely for the HEAD label. Gemini screenshots
preserved under D:/PlaySpotGeminiContinuation20261105/evidence; no blind integration.
At resume all local listeners/WSL were stopped. Resumed ONLY documented dedicated
daemon after registry BasePath check, verified same ID/data-root; resumed56821 relay,
9 core services/internal network/actual loopback verify PASS. No initialize/reset.
Browser connection initially timed out; new tab succeeded after bounded recovery.

Checkpoint A: BOTH actual cashier collection paths ACCEPTED on Dashboard24e78730.
Existing completed/unpaid8ed9db36: Live Operations→Finished Today→Booking Details→
Confirm Cash uses same canonical BookingCubit→checkout_booking_cash_atomic,
same owned open shift and durable request key as drawer. One actual UI click;
DB read confirms paid100, one payment100/commission15, one movement10000minor/
commission1500, one shift entry100, one canonical receipt. Operation
b49664e0-1c3d-4e19-be92-7e30ca257f8e, movement19f12f04-8ee9-4062-981f-40963ad71df1.
Reopening shows PAID and no collection action. No second real collection attempted.

New owner-created synthetic PC4 session8df1923f-cbe5-4810-8cc9-ea87f638f9e6:
start→in_progress/unpaid100/zero finance; cashier Manage Session→End play→completed/
unpaid/zero finance; drawer remains open and Record cash collection accessible.
Actual drawer confirm succeeds after24e78730. Independent read verifies exactly
one payment/movement/shift entry/receipt100, same branch0d67a040, cashierb4cf216a,
shiftc6583852; UI Paid and action disappears. No money actually changes hands.
New cashier-acceptance-safety.mjs runs13 rollback-only groups on this unpaid booking
before its real UI collection: missing identity/customer/foreign cashier, wrong/
missing/unknown/closed shift, revoked billing, successful canonical100/commission15,
lost-ACK replay and changed-payload rejection, full baseline equality after rollback.
Initial harness allowed wrong shift codes but effective contract is55000
OWN_OPEN_SHIFT_REQUIRED; corrected expected codes after inspecting existing guard.
No production financial/schema changes. No financial migration added this stage.

New preserved Dashboard artifact D:/PlaySpotReleaseDelivery/20261105/core-dashboard-
24e78730-local-assets, Web120.9s, archive SHA256
7b1dbb4507e89c1c467b5208fd9b5b07950f4b58c1d55099a4c585d41546747f.
Cashier51775 and owner51776 serve the SAME artifact with loopback56821 CSP.
Mobile51773 retains exact b079 build. These are review candidates, not frozen RC.
Evidence outside Git D:/PlaySpotFilmCapture/P1-branch-20261103:
cash-before/after-details-20261105.json, drawer-ended-unpaid/cash-after-drawer JSON,
cashier-acceptance-safety-20261105.json13PASS, cashier-{details,drawer}-paid-no-
recollect-24e78730-20261105.jpg. Existing all original RC/capture assets retained.

Checkpoint B IN PROGRESS: actual owner manual start reproduces stale room summary:
session feed updates2 but PC4 stays Available and occupancy1/45 until reload.
Create flow refreshes only bookings; room/stat reads depend on independent realtime.
Do not mark immediate room-state freshness accepted. Mobile AR400x900 agreed60
history screenshot exists; missing-destination AR400x900 remains separate pending.
Next: correct/verify post-mutation room refresh, missing-destination capture,
remaining targeted P1 acceptance and bounded RC build. Production/Play HOLD.

5 November continuation after fea3d008: Dashboard28618fe4 bundled release build
PASS147.1s; format1158 files/0changes; new artifact51774, archive SHA256
2ad7cbbe90a1604b25c0ec819e92b6c2468aece24c40cbccabcabe1ca446a134.
Actual original owner login→PC4 manual start now succeeds. Synthetic booking
8ed9db36-9876-42ce-ab1a-477ecd30f1af is100/unpaid; no money movement. Actual cashier
login→manage→End play succeeds, status completed still unpaid, zero movements.
Cash collection then failed visibly, with no payment/movement side effects.
Root cause traced: StationControlDrawer.show's root dialog forwards other shell
Cubits but omits ShiftCubit; collection throws before sending RPC. Same actor/
correct shift rollback probe succeeds canonically for10000minor; not a collection.
Dashboard24e78730 forwards the EXISTING ShiftCubit; no new shift/permission/backend
financial change. New root-dialog AR/EN tests reproduce old failure2/2, pass2/2
with fix; combined atomic-checkout regression6 PASS;2-item analysis no issues;
changed-file format2/0. Initial missing mock room stream harness failure retained.
New source build and actual receipt/retry acceptance IN PROGRESS, not yet PASS.
Original RC/artifacts preserved. Evidence in D:/PlaySpotFilmCapture/P1-branch-20261103:
owner-manual-start-unpaid-28618fe4-20261105.jpg, cashier-completed-unpaid-28618fe4-
20261105.jpg, owner-manual-28618-first/cashier-end/cashier-collection-attempt JSON,
station-cashier-scope-before-fix/station-cashier-atomic-final logs.
The earlier top-page occupancy/room badge lagged immediately after owner create;
fresh cashier login showed2occupied correctly. Immediate owner room-status freshness
needs focused follow-up; no claim that all operational displays are accepted.

Exact new implementation checkpoints: backend d98d6eab (new manual creation
authorization migration ONLY installed locally); Dashboard28618fe4 (no customer
pre-hold for manual writer; branch/actor/revision guard and inline failure).
Dashboard8 final focused tests PASS;4-item final analysis no issues. Earlier
harness spinner/mock-stream failures are retained in logs, not counted as passes.
Updated Dashboard Web build/actual authorized session cycle is in progress.
Mobile b079a28c actual transfer sheet now visibly explains missing destination,
shows authoritative16 deposit on80 quote, proof≠collection notice, and Submit
proof is disabled. Screenshot transfer-destination-disabled-en-b079a28c-20261105.jpg.
No third customer booking or funds were created. Authenticated AR/narrow rerender,
new Dashboard session/receipt acceptance and final RC freeze remain pending.

Stage C backend correction (5 November, after b079a28c): actual f041 browser
walk-in creation failed for BOTH cashier and owner. Rollback-only PostgreSQL
reproduction isolated BOOKING_CREATE_PERMISSION_REQUIRED: manual RPC required
bookings_create, absent from current catalogue; existing walk-in trigger instead
requires canonical bookings.manage. New CLI-created forward migration
20261105160518_manual_booking_permission_contract.sql aligns the entry guard with
canonical manage, retains the legacy check and existing stricter trigger, enforces
active profile/Auth and actual branch membership. Writer suffix, signature, owner,
grants, SECURITY DEFINER and empty search_path preserved. Unknown preimage aborts.
18 review groups passed,18 passed before applying ONLY this delta locally; expanded
FINAL21 groups pass against installed isolated PG17.11. Includes owner A/B, explicitly
granted/revoked cashier, foreign/room scope, customer/forged grant, inactive/banned/
deleted Auth, missing identity, unchanged unpaid/no payment/movement/shift entry,
canonical session start, idempotent migration and retained own/other hold rejection.
All fixture writes rollback; no permissions persisted, no hosted access or ledger
history change. Evidence manual-booking-auth-{review,installed,final}-20261105.json
in D:/PlaySpotFilmCapture/P1-branch-20261103. Final runner command:
node tooling/dev-stack/manual-booking-authorization.mjs PRIVATE REPORT (local only).

Second proven blocker after that guard: AddBookingDialog acquires a customer
checkout hold, then invokes the separate existing manual writer with user_id=NULL;
retained guard rejects its own hold as SLOT_HELD_BY_ANOTHER_USER. Rollback probe
and final21 groups confirm this; DO NOT weaken hold guard or delete active holds.
Dashboard correction in progress: remove this incompatible pre-hold from manual
flow only, retain canonical room locking/conflict checks, capture branch revision/
actor before confirmation, show failures inside dialog, and hide unauthorized
quick-create. Current f041 artifact still has the old pre-hold; actual session/
collection acceptance remains OPEN until reviewed new Dashboard build.

Mobile transfer destination correction044be7bd + test formatb079a28c has new
bundled release Web build152.7s, format739files/0changes, public local target/no
service role/hosted refs verified. New local candidate51773 under
D:/PlaySpotReleaseDelivery/20261105/core-mobile-b079a28c-local-assets; archive SHA
b73260a7e92225ca5024592b904df4a8be70020db43efe69e901c612c7e25a0b.
Actual login/Home owner-custom activity→eligible room displays NEW80; schedule→
server quote80/deposit16/balance64. Missing-destination disabled-state inspection
still pending. Earlier45e6d1bd remains60; candidate is not a frozen/accepted RC.

Stage C confirmed Mobile transfer instruction defect fixed after04e96ff7:
missing selected-method destination now disables proof submission and the handler
also fails closed; readable AR/EN guidance replaces `---`. Valid configured
destinations and existing settings retrieval remain supported. Button now says
Submit proof / إرسال الإثبات and explicitly states proof requires review, rather
than implying collection. No backend/Storage/pricing change.10 focused widget
tests passed (8 new AR/EN missing/selected/async destination cases plus2 existing
room-only100→deposit20 tests); targeted3-item analysis no issues. Logs
transfer-destination-tests/analysis-20261105.log outside Git. New runtime build
and missing-destination interactive check still pending; f4abadd0 browser journey
above deliberately precedes this source correction. Cashier logged in on f041
home branch A; beginning actual authorized walk-in, no collection submitted yet.

Stage B browser checkpoint (5 November, follows d6df4198): actual Dashboard
f0415079 owner selected authorized branch B, reopened room7d14066d, assigned
owner-created2951876b and saved Mixed override60 without changing base100,
non-gaming equipment or image. Actual Mobile f4abadd0 lounge activity filter60,
clear selection→base100, reselect→real booking schedule→server quote60/deposit12/
balance48 accepted. Browser created booking45e6d1bd-4097-4ad1-9f43-19d071d6ca59
with synthetic proof attached, pending/unpaid, zero movements/shift entries.
Owner then changed override to80 in the actual pricing dialog; reopening confirms
80. Mobile My Bookings→details still shows selected activity, agreed60/hour and
total60. Independent SQL confirms immutable snapshot revision2/rate60/deposit12.
Both browser screenshots and JSON saved in D:/PlaySpotFilmCapture/P1-branch-20261103:
owner-custom-mixed80-20261105.jpg, room-first-history-agreed60-after80-en-20261105.jpg,
room-first-after-owner80-20261105.json. This is synthetic local UI acceptance,
NOT confirmed funds/approval/Production compatibility. Original frozen RC intact.

Confirmed next blocker: transfer sheet showed missing destination `---` while
allowing proof submission and labeling it Confirm & Pay. No real transfer was
made. Next focused fix: fail closed for missing selected-method destination and
use truthful proof-submission wording; then cashier/session/receipt/branch UI.
Stage C and full audit acceptance remain OPEN; no new frozen RC/APK/AAB yet.

Stage A ACCEPTED locally (5 November): Mobile f4abadd004f7efaaa558fb1953ad7bb2fda663a8
Web with bundled CanvasKit82.9s, actual customer login and recovery of SAME browser
booking06ffe3f0 through My Bookings→details→Upload Payment Receipt. Synthetic owned
logo is visible in the private proof viewer. Independent SQL confirms receipt.png
association, pending/unpaid, total100/deposit20, zero movements/shift entries.
8 NEW real Auth/Storage/PostgREST + independent SQL groups passed, including
private download, public denial, cashier overwrite denial, wrong-booking path
denial, two canonical association retries and identical financial snapshot/one
booking. No actual transfer, funds attestation or approval. The image is synthetic.
Screenshot room-first-proof-recovered-en-20261105.jpg and API JSON outside Git.

Second local blocker: XFile browser blob XHR was denied by the local fixture CSP.
Allow blob: in connect-src of the active local-web-server only; explicit loopback
API/hosted-egress denial unchanged.3 server/security tests passed. No Storage/RLS
or hosted configuration changed. Server51770 now imports THIS worktree's reviewed
module rather than the old preserved checkpoint module. Client artifact remains
exact f4abadd0. Earlier builds135.2s/118.2s used CDN and cannot load under local
CSP; preserved logs/artifact, NOT accepted. Correct bundled builds Dashboard92.2s
and Mobile82.9s. New Dashboard f0415079 on51772, Mobile f4abadd0 on51770; artifact
manifests under D:/PlaySpotReleaseDelivery/20261105/*-local-assets. Mobile archive
SHA ad0c070350b1844a82592cf852a8a8efd31361e1b4cca5ecbc80fa9b81fea291.
Both compiled public-loopback config/no service role/known hosted refs checked.
No new frozen RC, APK/AAB or device acceptance claimed.

Stage B resumed: actual f041 owner B room reopened with no assignments, assigned
custom2951876b, saved and immediate reopen showed selected. Activity-pricing dialog
confirms Mixed override60; base100 and non-gaming equipment/image unchanged in
independent SQL. Screenshot owner-custom-mixed60-20261105.jpg. Earlier zero-create/
remove acceptance reused; no repetition. Mobile optional-clear/60-12 confirmation
and cashier/browser branch siblings are next; not yet declared accepted.

5 November recovery: both active worktrees and all original RC/recovery assets
preserved; no remote access/push/main/deployment. Same isolated daemon resumed,
9 core services/internal network/actual loopback bindings56821-56824 verified.
Dashboard branch source checkpoint f0415079dcff514b025eb67f7914a23f61319bbe
includes selected-branch refund dialog and shift-history generation guards;
47 recovered targeted tests passed and focused analysis0issues. New Web build
and browser acceptance pending; original16291 candidate does not contain this.

Payment-proof recovery source stage (follows24923e21): browser picker XFile was
converted to dart:io File, which cannot read browser blob URLs. Proof pipeline
now keeps XFile and uploads bytes with explicit MIME to the same private
user/booking/receipt path. File-size/type/read failures return no success. No
Storage policy change or new dependency. Native file compatibility tested using
a real temporary file; this is not Android device acceptance. Attachment response
must confirm success, matching booking ID and exact receipt path. Existing
booking details gain attachment retry for unpaid pending/upcoming requests;
retry performs only Storage + existing attach_my_booking_receipt, never checkout
or financial collection. Account change/duplicate taps/revoked permission/lost
attachment ACK are covered. 34 focused tests PASSED; initial test harness errors
(native XFile name semantics, multipart MIME casing and mock response request)
were corrected. 11-item analysis had2styleinfos, corrected; final4items0issues.
Actual updated Web upload/persisted association remains REQUIRED before PASS.

Independent current local read preserves booking06ffe3f0-ea4a-480a-b2f0-2660ecfb2696:
pending/unpaid, room-only total100/deposit20, receiptNULL, movements0/shift_entries0.
No duplicate request/collection was produced. It is not deleted or falsely paid.
The synthetic transfer destination was absent in earlier UI, no real transfer
occurred; proof upload must never imply receipt of money. Canonical handover
source/API results are separate from interactive acceptance. Next: commit source,
build exact revisions, recover the SAME request via real Web UI, verify private
object/association and unchanged ledgers, then activity60/12 and cashier journey.

Latest Mobile functional checkpoint24923e21843bfce835bbc3fdd220428974a68207:
room-only deposit/quote field corrections committed,33 targeted tests passed,
analysis8items then final4changeditems0issues, Web build117.8s. New candidate51769
under20261104/core-mobile-24923e21; archiveSHA
b57a2df213347e0e31f46cc1a9dd025d2ab2a95f0ea366467de4012f66ddb230.
Compiled loopback public key, no service-role or known hosted refs verified.
Actual transfer-sheet/booking acceptance on THIS build remains in progress.
Dashboard selected-branch lounge toggle source fix separately tested (1 combined
guard/widget test with real permissions Cubit;2-item analysis0issues), not yet
built/browser accepted. Refund/history siblings remain open. No new RC freeze.

Room-only deposit correction stage follows5d8cc7df. Actual5d8 Mobile browser AR
Book a Room action now navigates correctly (bounded button fix ACCEPTED for that
interaction), ordinary room selected→Thu5Nov01:00→checkout authoritative100,
deposit20, balance80. BEFORE any confirmation, transfer sheet incorrectly requested
100 because CheckoutBottomPayBar restricted deposit/postpay logic to nonempty
activity IDs. Removed that restriction: accepted server deposit controls transfer
instructions for ordinary AND activity bookings; invalid required deposits fail
closed into quote retry, never full-amount fallback. No collection occurred.
Also confirmed interval quote RPC returns final_total/controllers_amount/
has_peak_rates, while DTO read total/extra_controllers_amount/has_peak; the first
mismatch fabricated a0 estimate despite100 room subtotal. DTO accepts canonical
and legacy aliases, requires finite nonnegative total, never guesses missing0.
Transfer amount label is now Amount to transfer; Wrap fixes actual400px AR/EN
amount-row overflow found by new widget tests.33 focused tests PASSED, including
real transfer-sheet widget amount20 for room-only100, both locales, postpay with
and without activity, quote retry/stale acceptance and estimate regressions.
Initial widget tests failed on overflow; fixed rather than swallowing errors.
No new customer booking/transfer/financial acceptance claimed yet. Current
synthetic recipient configuration is absent, so no real external transfer allowed.

Dashboard16291f4d actual owner B opened custom activity pricing→Mixed→60→saved;
then removed assignment→saved→IMMEDIATE reopen showed unchecked, confirming the
post-save refresh fix in the browser. Independent SQL proves activities[], base100,
deviceNULL/other/no screen/controllers and original image preserved. Existing
AppMultiImagePicker fails to render its initialUrls (shows0/8 although saved image
exists); presentation issue OPEN, not lost image data. Room-only booking next,
then reassign custom activity and verify60 booking / optional removal / history.
New reviewed Web candidates: Mobile5d8cc7df51767 build129.6s; Dashboard16291f4d51768
build106.6s, full hashes/manifests under D:/PlaySpotReleaseDelivery/20261104.
Both local public key/no service-role/no known hosted refs verified. Frozen RC
unchanged. Cashier receipt/session and branch siblings/refund/shifts/toggle OPEN.

Bridge preservation: actual isolated git root is deepseek-harness/default-workspace/
isolation/playspot-bridge-ws, master8b5a2b74d28d148cbbda727205ffd13751e2b149 over
f8760b6. Tracked tree clean;16 untracked bridge_dashboard_demo files copied with
relative paths and SHA256 manifest outside Git (bridge-untracked-demo-preserved).
Export source/playspot_bridge is NOT the Git root. No tests rerun,53-pass historical
claim NOT newly verified; no Bridge merge/execution/hardware operation.

Interactive blocker follow-up (4 November, Cairo): owner reopened the new room
with every activity unchecked, then assigned2951876b-0b5f-4c72-bd24-a2faa8d21c4c
LOCAL Room-first Cards UI. Actual save closed; independent SQL confirms one
assignment, base100 and equipment/image unchanged. Old058 list did not refresh,
so immediate reopen still presented old assignments: confirmed source cause is
RoomCubit successful writes setting status only, relying entirely on realtime.
Focused correction force-reads after create/update/archive, scopes rows, discards
late branch/generation or newer realtime responses; forced reads never substitute
stale cache on error.17 Dashboard tests passed,5-item analysis0issues. New build
and rendered retest pending; do not overwrite058 candidate or original RC.

Mobile840 actual customer login→Home→B lounge→new room→select Wed4 without
activity displayed100 and Book a Room, but accessibility-enabled Web click hit
the room behind the sticky action. AppButton lacked a semantics boundary/role;
label merged into the entire page. Added its own bounded button semantics and
explicit enabled tap action; excluded duplicate descendant gesture semantics.
2 focused enabled/disabled tests passed (bounded rect, action, tap/no behind tap),
2-item analysis0issues. Source fix does not alter booking/pricing. New release Web
build and real browser retest are REQUIRED before claiming blocker resolved.
Timer840 after capture mobile-active-overtime-after-en.jpg shows positive HH:mm:ss
and OVERTIME, Home banner also overtime. Owner screenshots created-zero and
reopened-no-activities saved; customer booking confirmation/cashier remain OPEN.

Room-media acceptance stage follows840b873d. The isolated WSL distro was stopped;
verified registry storage and documented daemon script, resumed the SAME daemon
a5425fa1-5622-4997-8e86-a80a06cec53d /var/lib/playspot-docker, then start.ps1
WITHOUT Initialize. Nine core services/internal network/actual loopback bindings
verified. No reset, historical replay, Edge retry or Docker Desktop start.
Dashboard058 on51765 owner authenticated and selected B. Room catalogue now
renders all3 types; actual room-create failed because room-assets AND lounge-assets
were absent (Storage NoSuchBucket), before a room write. Added local-only
prepare-room-media.sql/mjs: public synthetic room images, narrow branch+rooms_manage
INSERT, live Auth/profile checks, no UPDATE/DELETE or changes to3 receipt policies.
Rollback SQL7 checks, applied SQL7 checks and real Auth/Storage API7 checks passed
(owner allowed; customer/anon/foreign/path/overwrite denied; public image read).
This is NOT a hosted migration or proof of hosted Storage compatibility.
Actual Dashboard then saved ZERO-activity room7d14066d-45f7-464c-ab65-5683916b9d2c
in B3d494eba-442a-4cf4-aee4-9389d917a88f: LOCAL Room First Acceptance 03, base100,
standard_room, device_typeNULL, other, screen/controllersfalse/0, activities[].
Independent SQL evidence room-first-zero-activity-persisted.json. Create dialog
closed on success; list did NOT immediately include new room without realtime:
confirmed refresh-after-save acceptance defect to fix, not an unsuccessful create.
Reopen/assignment/pricing/customer journey/cashier remain pending.
Mobile840 Web build PASSED111.2s; packaged NEW review candidate51766,
archiveSHA80c679cbaba41cba3f30b4c1728fd52c70e0d7c08b3478cc7e773aaef7a9a2fb.
Dashboard058 archiveSHA3d34f5e0ef86ad1a06d92c73eb7bfc1f1e4830b18d4bb1903bdd767f7e160153.
Both artifact.json record exact source, loopback API/public anon, no service-role
or known hosted refs. Original frozen RC/captures and075 artifacts preserved.
Evidence D:/PlaySpotFilmCapture/P1-branch-20261103; Production/release remains HOLD.

Session display stage (commit containing this entry) follows00b31d49. Actual local
customer browser075479e4 exposed a fixed active session clock -50:-6:-43 and Home
claiming Session ended while the authoritative record remained in_progress. Detail
clock now formats absolute overtime magnitude with explicit LTR. AppText's explicit
textDirection had only affected measurement; both rendered Text paths now honor
it (implicit/default direction unchanged). Home banner says overtime rather than
completed, and Open Time shows elapsed duration with no invented countdown arc.
Server start/end timestamps, lifecycle and all financial amounts are unchanged.
15 focused display/activity widget/contract tests passed,5-file analysis0issues.
Before capture mobile-active-overtime-before-ar.jpg preserved; new source still
needs build/rendered after capture.075479e4 artifact must NOT be represented as
containing this fix. Continue room-type/Room-First acceptance first; scope remains
attachment00e234b9, local only, no push/hosted access/deploy.

Continuation00e234b9 verified the room-type checkpoint: Dashboard clean at
058ea1222076da4a8c3b9af4821fd44fbc10ead8 overa463c662. The real local space_types
table had ZERO rows (not a missing column, branch query or RLS denial). Explicit
synthetic-only prepare-room-space-catalog.mjs inserted open_area/standard_room/
vip_room,3 owner-readable rows, no existing rows overwritten or schema changed.
Evidence room-reference-catalog-prepared.json outside Git. This is reference test
data, NOT a production default/migration.058ea122 ends false perpetual loading,
offers catalogue retry on empty/failure, validates before uploading, and resolves
legacy Private classification instead of silently assigning the first Open Area.
14 focused tests passed (AR/EN zero-activity create, legacy classification and
empty catalogue without upload; catalogue/selector contracts), analysis0issues,
Web release build passed194.4s. New058 artifact/browser still to package/accept.

Actual browser on Dashboard a463c662,127.0.0.1:51763: owner login→B→room editor→
created LOCAL Room-first Cards UI, category board_game; activity appeared as an
UNSELECTED optional chip with edit action; existing Cards/Football stayed selected.
Capture room-first-owner-created-en.jpg. No room save/assignment change claimed.
Mobile075479e46351160d334dcbc0715199b3dd5d1992 Web build passed124.1s; candidate
51764, actual customer Arabic login→active session→Home→lounge detail navigation.
Initial session clock exposed signed remainder bug (-50:-6:-43) in overtime;
fix currently separately tested10/10 and awaiting its local source checkpoint.
No backend timing/billing change. Browser Room-First bookings and cashier lifecycle
remain unfinished. All evidence D:/PlaySpotFilmCapture/P1-branch-20261103.

Client consolidation stage: Dashboard a463c662edf2d15a428d679db1651902b6d4c4d7
adds actual owner-scoped catalogue create/edit and zero-activity room save, keeps
scope through DTO/cache, preserves hidden pricing fields, scopes pricing provider
to branch/revision, guards Open Time with selected-branch policy/session authority.
Walk-in hold now sends actual authenticated actor (previous null caused42501);
confirmation correctly says session start does NOT collect. Mock contract and
AR/EN room/editor tests passed; no real collection claimed. Source branch remains
codex/branch-context-isolation-20261103; original139ef002 worktree untouched.
Web release build passed121.2s, local56821, JS/bundled CanvasKit; not frozen/accepted
yet.70 bounded tests +9 final changed tests (overlap); changed-source analysis clean.

Mobile stage (commit containing this entry): reviewed/adapted DeepSeek batch1,
accepted quote token for room-only retry/stale-price acceptance, truthfully tracked
proof attachment, literal hourly unit/localized durations, Home/Search error retry,
safe filter selection retention, activity/multi-room previews and distinct subtotal
vs add-on total labels.63 bounded tests plus updated checkout16 passed (overlap),
changed-source analysis clean. No visual-polish package/golden blindly integrated.
See [independent audit and Room-First disposition](audits/INDEPENDENT_UI_TRIAGE_ROOM_FIRST_20261103.md)
for ALL7P1/13P2 statuses and remaining gates. Task A/B are NOT declared complete.
Local backend is now d537df4e plus a3481ebf, not the old frozen a92e9c53 baseline;
original RC files/captures remain unchanged. New candidate interaction is next.

Room-First backend stage follows security commit a3481ebf0d27a3fc988edafb211852a074907ad4.
Reviewed/apply-local-only migrations, in order:
`20261103152000_owner_scoped_room_activities.sql` adds nullable lounge ownership to
the EXISTING activity catalogue, owner-scoped create/edit RPC, and cross-lounge
assignment/move guards. Global catalogue remains super-admin-managed. Custom names
use stable UUID namespaces so owners can independently choose the same label;
scope cannot move. No parallel activity/device/booking entity or pricing engine.
`20261103154000_room_first_checkout_quote.sql` reuses canonical quote persistence,
fingerprinting, replay, stale-price/deposit protections for room-only requests.
The existing `activity_quote_id` wire name remains for backwards compatibility;
new clients send it even without an activity. Old clients omitting it keep the
existing legacy path (a lost-response retry there still fails closed with55000,
rather than returning a stored receipt; no invented collection).

Actual PostgreSQL17.11:22 Room-First groups passed (zero-activity non-gaming room,
room quote100/deposit20, custom Cards60/deposit12, owner/cashier/customer/foreign/
inactive/Auth-banned denials, cross-branch assignment/move denial, replay conflict,
base100→110 stale rejection, original100 and activity60 agreements unchanged after
updates/removing all assignments). Fixtures rolled back. Only the two reviewed
deltas committed to existing local synthetic stack, no hosted access/ledger repair.
Existing activity checkout28 groups and financial integration13 groups passed on
that installed result. Reports D:/PlaySpotFilmCapture/P1-branch-20261103/
room-first-{preview,applied,activity-regression,financial-regression}.json.
Dashboard owner-create/edit, zero-activity dialog, scoped DTO/cache work and Mobile
accepted-quote propagation are being verified separately; no interactive Room-First
acceptance or new frozen RC claimed. Independent DeepSeek audit remains open.

Security stage (3 November): isolated branch `codex/core-release-consolidation-20261103`
at D:/PlaySpotWork/mobile-core-consolidation-20261103 starts from573f8392. New
forward-only `20261103143500_booking_read_branch_authorization.sql` closes the
membership-only booking-page read and corrects the older list's profile-home-only
scope. IMPORTANT clarification: the synthetic cashier DOES have B membership,
but lacks `bookings.view`; this was a granular permission bypass, not proof of
access without membership. Both privileged readers now require active profile,
live Auth identity (not banned/deleted), operator scope AND owner/read authority.
No query/projection, booking or financial rows changed. Existing input signatures,
function OIDs/security contexts and authenticated execute grants preserved;
anonymous execute revoked. Unknown function preimages fail closed.

Actual local PostgreSQL17.11 regression:23 scenarios /46 RPC cases passed,
including allowed owner A/B, explicit cashier grants, revoked permissions,
inactive/banned/deleted identities, customer/forged override, foreign branch,
anonymous and service role without identity. Fixtures rolled back; migration
idempotence and unchanged authorized A response/projections checked. Applied ONLY
this new delta to existing synthetic56821/56822 stack after preview passed;
no migration-ledger repair. Real password-authenticated API: owner B list/page200;
cashier B list/page now403/42501 (live already403). Evidence:
D:/PlaySpotFilmCapture/P1-branch-20261103/booking-read-{preview,applied}.json and
D:/PlaySpotFilmCapture/branch-api-results-20261103.json. The historical source
variant's denial/projection preservation passed, but its authorized SELECT has
existing timestamp/time mismatch42846 against this fixture; NOT accepted as a
compatible replacement and NOT replayed. Release stays HOLD. Task A/B remain open;
next implement verified Room-First gaps and review DeepSeek patches, plus trace
cashier walk-in42501 without weakening the canonical financial path.

Owner clarification3November: independent UI audit triage AND Room-First/owner-
created optional activities are outstanding approved implementation assignments,
not previously completed milestones. Latest attachment515be7a4 permits reviewed
isolated LOCAL schema fixes/tests; no hosted access/migration/push/deploy/main/Play
upload. Core security→UI audit/Room-First→RC; experimental Bridge comes afterward
and stays outside the core RC. Do not claim all7P1/13P2 findings fixed.

Dashboard source isolated at D:/PlaySpotWork/dashboard-branch-isolation-20261103,
branch codex/branch-context-isolation-20261103:6fbc0848→0ad64c07→e925928a.
Profile membership stays unchanged. Existing permission branch becomes operational
read/navigation scope; permission state includes branch/revision. Rooms clear on
scope change; stream/fallback/mutation generations reject late A results. Edit/
create/delete and pricing editors capture branch authorization/revision; stale
forms cannot submit after A→B→A. Stats, sessions, live operations, history/swap,
dashboard shortcuts/refresh/open-shift targets aligned. e925928a fixes an ACTUALLY
reproduced missing BookingCubit in dashboard New Booking: use the shell navigator.

Actual checks:225 bounded Dashboard tests passed (rooms/permissions/analytics/core
utils plus shift/request scope and router guards); new nested-navigator AR/EN quick-
booking tests2/2 passed. Full analysis clean before final one-line dialog fix;
touched final dialog/test analysis clean. Format1152 files0changed. Release Web
builds6fbc0848,0ad64c07,e925928a passed; bundled CanvasKit, explicit loopback56821.
Original139ef002 archive SHA85e4bbd0... unchanged. Original Mobile runtime paths
still exactly match fbd5b271. Source/refactoring work is NOT a Production release.

Real browser on6fbc0848/0ad64c07: owner A45rooms→B1room→A45→B1; correct room edit
opens, AR/EN checked. Mixed Cards60 saved; unified100 and activity-specific60/100
saved and authenticated read back. Restored original mixed Cards80/Footballbase100
through UI (revision8); no old bookings repriced. e925928a build exists; its final
browser check/package is next, not yet claimed. Evidence outside Git:
D:/PlaySpotFilmCapture/P1-branch-20261103.0ad package/server51762 and intermediate
6fbc package/server51761 remain separate; frozen139ef002 stays51751.

Confirmed isolated backend blockers: get_all_bookings_admin seven-argument version
rejects owner B42501; get_lounge_bookings_page returns B bookings to unauthorized
cashier despite get_live_bookings_with_items denying42501. Do NOT switch clients
to weaker endpoint. Both owner room saves allowed in rollback-only SQL; cashier
foreign-branch room save denied42501, exact room records unchanged. Real cashier A
walk-in attempt on0ad returned42501 Not authorized; local read confirms ZERO
bookings containing LOCAL RC Branch QA. No successful collection claimed. Effective
function snapshots retained in evidence; investigate helper/trigger authorization
and transaction behavior before changing canonical finances.

Git incident independently checked: canonical worktree HEAD79d6cc4c/runtime diff0;
gitdir D:/playspot_V2/.git/worktrees/acceptance-dev-integration-20261030, common
D:/playspot_V2/.git. fsck --full --no-reflogs --unreachable exit0, no missing/corrupt
objects;11 unreachable commits preserved, no gc/prune/reset. Reflog confirms DeepSeek
temporary635ff9c3→51738c4f then restored79d6cc4c. Added local recovery refs
codex/preserve-deepseek-{635ff9c3,51738c4f}-20261103. Original recovery worktree's
dirty AGENTS/handover preserved, binary patch saved outside Git. No existing work
was discarded. Original Dashboard worktree remains clean139ef002.

DeepSeek packages found under C:/Users/salah/OneDrive/Documents/deepseek-harness/
default-workspace: handover/20261103-deepseek-mobile-ui-batch1 and
handover/20261103-deepseek-visual-polish; audit/PLAYSPOT_UIUX_AUDIT_RC-20261102-en.md;
PLAYSPOT_BRIDGE_DEEPSEEK_IMPLEMENTATION. Standalone Mobile gitdir is its own.git,
HEADdbab3d7 over a71b981; Dashboard standalone HEADdb3c72d over1e675a7 snapshot of
e925928a. Both clean at inspection, NOT integrated. Bridge/source dirty hardening
must still be inventoried; do not assume53tests cover final files. Package content,
golden differences, remaining audit findings and Room-First contracts remain to
review/implement after the urgent booking-read guard. No blanket patch acceptance.

### Actual emulator/browser acceptance — partial; P1 branch-context HOLD

Current task is the documentation commit containing this entry after `61404a89`;
compiled Mobile `fbd5b271`, Dashboard `139ef002`, backend `a92e9c53` unchanged.
The older "owner execution pending/no device" section below is historical and is
superseded by [the executed acceptance report](audits/EMULATOR_DASHBOARD_ACCEPTANCE_20261103.md).

New isolated API36 AVD PlaySpotRC20261102 (1080×1920, emulator-5580) installed the
frozen local APK with explicit56821 adb reverse. Real customer login, Home,
activity filter→matching lounge/rooms→scheduler→server quote60/hour→request-sent
dialog executed. Read-only local PG verified booking
3e14fee2-5f63-4cb8-b2dc-d8c0738d0c41 pending/unpaid, immutable Cards60 snapshot,
one hour, no required deposit. This is NOT owner approval or collection.
Existing history displays activity/agreed rate; locating the new request in UI
remains pending. Real Owner login/overview and separate Cashier login/live map/
walk-in dialog (cancelled) executed; AR/EN browser1366×768 checked.

**Confirmed P1:** owner switches branch header/shift, but Rooms resolves scope
from LoginCubit original lounge rather than LoungeCubit selected branch; old
rooms remain editable under new header. Overview retains old metrics and live
booking reload fails. Reproduced twice; no room change submitted. Not evidence
of an RLS bypass. Do not accept owner activity/pricing configuration until fixed.
Next task: align operational branch context in scoped providers/read/write paths,
clear old data, reject late replies, and test A→B/denied B/auth changes. Diagnose
the live-booking failure without weakening authorization. No rushed source patch.

Assets outside Git: D:/PlaySpotFilmCapture/RC-20261102-fbd5b271/Assets;
CONTACT-SHEET.html, manifest.json (hashes), README, QA report, actual PNG Mobile
screens/JPEG browser screens and genuine33-second portrait recording plus30fps
editing copy. Full decode passed. Incomplete initial recording/splash quarantined
under QA, excluded from visual index. Diagnostic fixture names/placeholders remain.
Package is PRE-RELEASE/SYNTHETIC, owner approval required; not finished commercial
footage. Runtime sibling contains private emulator/auth storage: NEVER distribute.

Runtime stopped mid-execution; restarted existing dedicated daemon/relay only,
verified original daemon/storage/internal-network identity, reused preserved AVD,
and reran frozen artifact/source/loopback checks. No reset, migration, fixture
rewrite or Edge retry. Customer session persisted. No new builds or unrelated
suites. No hosted access/push/deploy/main/Play changes. Old dirty recovery worktree
and all source commits preserved. Production/public release remain HOLD.

Pending: owner branch fix, pricing-mode configuration, deposit/stale-quote UI,
new booking history lookup, actual session/checkout/reconciliation through browser,
Mobile English/search/error coverage, Dashboard recordings and physical-device
acceptance. Existing API tests do not close these interactive gates.

### Frozen interactive acceptance prepared — owner execution pending

Acceptance tooling/docs are this local task commit after `1b615a04`; all compiled
application source/artifacts remain unchanged: Mobile `fbd5b271`, backend `a92e9c53`,
Dashboard `139ef002`. Both working trees' runtime paths match those revisions.
Artifact hashes verified against the immutable1b615a04 evidence. Read-only local
PG17.11 marker and two discovery function bodies match reviewed SQL; projection
metadata is installed. This is focused identity/contract verification, not another
full catalog audit or proof of hosted compatibility. No schema/financial writes.

New tools: `tooling/release/launch-frozen-rc.ps1`, `verify-frozen-acceptance.mjs`,
`install-frozen-android.ps1`. Launcher verifies exact dedicated WSL storage/daemon,
nine core/internal-network services, archives/extracted files/served main JS/CSP
and compiled public-key match before serving frozen real main.dart applications.
Start/stop/reuse tested; stop matches PID+creation time+command and preserves backend.
Fixed PowerShell JSON timestamp normalization in new stop tooling; verified two
owned processes stopped, backend56821 stayed reachable, then restarted. Windows
PowerShell5.1 NoBrowser launch passed; Node/PowerShell syntax checks passed. Installer
ValidateOnly/public-key check passed, selected-component array parsing checked.
No device connected, no reverse/install/app-launch action or browser interaction.

**Ready URLs:** Dashboard http://127.0.0.1:51751/?lang=ar and Mobile Web
http://127.0.0.1:51752/?lang=ar; current HTTP200/CSP and frozen JS verified. Background
servers run from delivery/serve/*/build/web; no rebuild, offline preview or hosted
fallback. OS-reported local web addresses are loopback; source binds127.0.0.1.
Availability is point-in-time; owner can restart with the checked launcher.

Desktop **PlaySpot RC - Start.cmd**, Dashboard/Mobile links, **PlaySpot RC Accounts**,
**PlaySpot RC - Android instructions.txt**, **PlaySpot RC - Checklist.md** and
**PlaySpot RC - Results.md** prepared. Private account export at
D:/PlaySpotIsolated20261030/owner-rc-access-20261102/LOCAL-RC-TEST-ACCOUNTS.txt has
owner/SYSTEM-only inherited ACL; original Desktop account file unchanged. Four
EXISTING synthetic identities authenticated on56821, including separate deposit-
branch cashier; no account creation/reset. No password/token/key in Git or reports.
Credentials export is restricted to that protected location, not normal startup.

Manual data observed without mutation: deposit branch Cards80 from the previous
snapshot test; owner must set60 through Dashboard before testing60/deposit12.
No-deposit branch Cards60; assigned Football inherits100. Exact names/steps,
USB reverse/install commands and a conditional independent network-backend/real-
identity Google Play plan are in [the acceptance checklist](audits/FROZEN_RC_MANUAL_ACCEPTANCE_20261102.md).
Clearly labelled synthetic PNG upload fixture is in delivery/manual-test; no real funds.
Sanitized readiness/launch reports: frozen-rc-readiness-20261102.json and
frozen-rc-launch-checkpoint-20261102.json in the existing evidence directory.

**All nine owner interactive cases remain PENDING; Android count0.** No new confirmed
application defect from this preparation. Owner records actual device/browser
outcomes and booking/receipt IDs in Desktop Results; fix reproduced P0/P1 only.
Next prerequisite: owner-driven fresh browser/profile and selected USB Android
acceptance. Subsequently authorize a NEW independent reachable synthetic backend/
non-production OAuth/FCM config and normal-identity AAB; upload needs separate
authorization. Production recovery/schema/privacy gates remain HOLD. No Production/
Hosted Staging/Edge retry/push/deployment/main/store action or repeated Flutter suites.

### FINAL continuation package — fbd5b271 (supersedes earlier packages)

Mobile source `fbd5b271c9fa34a2fa2b2b89e3c9fc2dd212a6f2`; backend discovery
source `a92e9c53f082a011ef6331b4302978878f1d986c`; Dashboard source unchanged
`139ef002f5bdaf407c61962bc51591f8a68b9310`. Same review branches, no dev/main changes.
Final source fixes discovery intent/rates AND preserves valid selected rooms across
display-section filters. After reproducing the latter denial,35 focused tests,
affected analysis (4.5s), format728 files and actual guest/customer selection-to-
quote60/deposit0 passed. Earlier80 tests and overlapping12 rate/widget checks are
preserved evidence; do not sum repetitions. No new DB change after a92e9c53.
Reuse its10 discovery/13 financial/refund groups and unchanged feature-gate suites.

**USE THIS DELIVERY:** `D:/PlaySpotReleaseDelivery/20261102/final-local-rc-fbd5b271`.
Fresh signed AAB94.4s/APK11.6s and bundled Mobile Web117.0s succeeded; Dashboard
bundled archive reused with identical verified hash. All target loopback56821;
Android .local identity/version and actual manifests/signing/privacy/static16KB
checks passed. Actual compiled private-key/known-hosted-endpoint checks passed.
JAR warning logs retained. Reports: activity-final-local-rc-android-20261102.json
and activity-final-local-rc-web-20261102.json under the existing evidence directory.
Earlier artifacts/keys/private fixture data preserved; no device install, browser
acceptance, generated splits/16KB runtime/OAuth/FCM/CI or hosted readiness claim.

GO isolated local RC testing. Interactive feature acceptance remains pending; no
known reproduced P0/P1 remains in covered contracts. **Google Play testing HOLD:**
real-device/browser acceptance, an explicitly authorized reachable compatible
synthetic backend, normal com.playspot.client build/config/version, policy/reviewer
access evidence and separate upload authorization. **Production HOLD:** verified
restorable recovery, effective hosted compatibility, ordered reviewed migrations
and the two preserved historical version conflicts. Production recovery gates
apply to Production rollout; an independently isolated Play test needs its own
backend/acceptance gates and does not require importing Production data.

Next agent: freeze features, use this package for owner/customer/cashier AR/EN
interactive local acceptance on an authorized Android device and actual Dashboard
operational screens. Current ADB count0; do not retry previously blocked tooling.
Do not rerun unchanged suites/rebuild this source, select a hosted target, push,
deploy, alter main or upload local artifacts. Refer to updated RC gate matrix for
exact public-test prerequisites. No Production/Staging or other remote access.

### Earlier a92e9c53 local RC package — 2 November

Final review follow-up: scope booking eligibility to the discovery predicate,
not the room-section display filter, preserving valid multi-room choices across
sections. Shared predicate avoids diverging refresh/selection rules. Regression
reproduced false eligibility before the fix;35 focused state/selection/race tests,
affected analysis and actual anonymous/customer-to-quote phase passed after the
fix. Final packaging at this follow-up source supersedes preserved a92e9c53 files.

**IMPLEMENTED/TESTED locally; interactive ACCEPTANCE and public release HOLD.**
Mobile + backend source `a92e9c53f082a011ef6331b4302978878f1d986c` on
`codex/activity-rate-contract-20261101`; Dashboard unchanged
`139ef002f5bdaf407c61962bc51591f8a68b9310` on
`codex/activity-pricing-controls-20261102`. Discovery continuity below is now
included in freshly signed AAB/APK and bundled main.dart Mobile Web artifacts.
Dashboard source did not change: reused its verified bundled archive and rechecked
hash/ZIP/configuration. Exact artifact reports under the existing evidence directory:
activity-discovery-android-artifacts-20261102.json and
activity-discovery-web-artifacts-20261102.json.

Delivery: `D:/PlaySpotReleaseDelivery/20261102/discovery-continuity-a92e9c53`.
Signed local AAB110.1s/APK13.0s; bundled Mobile Web122.2s. Actual manifests:
com.playspot.client.local,1.0.0+1,min24/target36/compile37; normal identity preserved.
Actual AAB/APK upload cert matches existing key; bundletool, ZIP CRC/unique entries,
APK v2/16KB zipalign and eight64-bit ELF alignments passed. Actual compiled payload
checks confirm loopback and absence of private server key/known hosted endpoints.
Firebase remains off locally. Retain JAR entry-order/self-signed/no-timestamp warnings;
no generated split, install,16KB runtime, OAuth/FCM or Play validation claimed.
ADB device enumeration is zero. Local configuration/key.properties remain ignored.

Final source checks: Mobile80 targeted tests; final overlapping rate/widget12;
format728 files unchanged; full analysis exited0 with three style infos corrected,
final affected-source/test analysis clean (13.8s). New10 SQL discovery groups plus
13 existing financial/refund groups passed. Actual fresh anonymous and synthetic
customer Mobile source/presentation-to-canonical-quote path passed60/deposit0;
hold released, no new booking or collection. Reuse unchanged prior Dashboard45,
Open Time19/5, branch14, no-deposit31 and deposit/settlement client evidence.
These are distinct evidence levels; do not add repeated counts. CI not run.

Source preflight at a92e9c53:11 forward additions vs local dev8d3d9e64, no invalid
new filenames; expected exit1/HOLD for the SAME two historical duplicate versions
and unknown hosted baseline/recovery. No historical rename/replay/ledger repair.
Local dev/main preserved in both repositories. Locally cached origin/dev refs:
Mobile50cc1ce2829704a4fc96c4fb41709e029229f434 and Dashboard
11d0c740341c6aad529e2b9ddb5da86be4f70d8e; these were NOT refreshed or independently
confirmed remotely in this stage. Original D:/playspot_V2 dirty AGENTS/handover,
all worktrees, keys, old artifacts and private fixtures remain intact.

**GO: isolated local RC testing/stabilization. HOLD: accepted feature/public RC/
Production/Play.** No known reproduced P0/P1 remains in the locally covered feature
contracts; unperformed interactive/device/hosted checks remain mandatory gates.
Next agent: use this frozen package for real AR/EN customer/owner/cashier browser
and authorized-device acceptance; fix reproduced release defects only. Do not
repeat completed setup/suites, retry blocked UI tooling, start Bridge, select a
hosted backend or upload these local artifacts. Public testing needs a separately
authorized reachable compatible isolated backend, normal identity/version, recovery/
compatibility and policy gates, then explicit upload authorization. Detailed gates
remain in RELEASE_CANDIDATE_GATES_20261102.md. No hosted access/push/deploy/main change.

### Discovery-to-booking continuity correction — 2 November

Implementation `a92e9c53` after `c8db0225`: actual discovery cards lost the
server-matched activity/game while opening lounge details, which showed unrelated
rooms/base100 instead of Cards60. Additive forward migration
`20261102211000_activity_discovery_selection_context.sql` supplies optional server
IDs using the existing catalogue/price/RLS rules. Mobile preserves them through
LoungeModel/navigation, room filtering, refresh and existing booking parameters;
selected activity prices and ambiguous From previews now use catalogue rates.
Explicit All/category changes replace discovery intent; legacy results remain valid.
Dashboard source remains `139ef002`, no redesign or new financial policy.

10 new rollback-only PG groups passed, reviewed migration applied ONLY locally,
then10 installed-schema groups passed; unchanged financial/deposit/refund13 passed.
Mobile80 focused tests passed; final overlapping rate/widget12 passed. Style infos
from full analysis corrected, affected analysis clean. Actual anonymous/customer
Mobile API discovery -> room -> booking selection -> canonical quote60/deposit0
passed; temporary hold released, no new booking or collection. No UI E2E claim.
Evidence/details: [ACTIVITY_DISCOVERY_CONTINUITY_20261102.md](audits/ACTIVITY_DISCOVERY_CONTINUITY_20261102.md).
Preserved prior source, original dirty files and all private fixtures. Next safe
stage completed: rebuilt Mobile local artifacts at this source; unchanged Dashboard
artifact remains valid. Latest package/checkpoint is above. Public RC/Production/
Play HOLD and all hosted/push/main restrictions remain in force.

### Final local feature freeze / RC artifact checkpoint — 2 November

Source branches remain `codex/activity-rate-contract-20261101` (Mobile/backend)
and `codex/activity-pricing-controls-20261102` (Dashboard). Runtime/build source:
Mobile/Android `fd11bdc0d054ac4a512900555df7f5540b3eac49`, Mobile activity flow
`764d40f98b389d8b46f37eee14e94aaa5bfeb22d`, backend no-deposit `a847effe`,
branch guard `6393167f`, Open Time `833bc9b0`; Dashboard
`139ef002f5bdaf407c61962bc51591f8a68b9310` (includes `5390632a`).
Local dev/main refs, all other worktrees and the original dirty AGENTS/handover
are preserved; no merge, remote operation or hosted connection occurred.

All three named functional gates now have isolated database + actual Auth/API
evidence. Feature code is connected across the real clients; this is NOT final
interactive acceptance. Final focused tests: Mobile46, Dashboard45, PG28 pricing
+13 finance/refund +14 branch +19 Open Time +31 postpay (105 groups). Additional
authenticated API/concurrency and actual Dart client phases are recorded separately,
not counted twice. Both full analyses clean; formatting727/1149 files unchanged.

Full `main.dart` release Web builds with `--no-web-resources-cdn` passed:
Dashboard151.2s and Mobile188.3s, bundled CanvasKit verified. Final archives:

- Dashboard-139ef002-BUNDLED-LOCAL-ONLY.zip: 16,818,935 bytes,
  SHA256 `85e4bbd010fe408fed388eda39b3d38300b37b6c159d30c0e1c0c990848cf6ce`.
- Mobile-Web-fd11bdc0-BUNDLED-LOCAL-ONLY.zip: 26,658,976 bytes,
  SHA256 `5ab5ebcaf0ff16de4435376d968f68b8f19ac2711e7814fadc975098b214e43d`.

Final signed Android builds after the manifest privacy fix passed (AAB95.4s,
APK12.6s); actual AAB manifest confirms five unwanted advertising permissions
absent. `com.playspot.client.local`,1.0.0+1,min24/target36/compile37; normal
`com.playspot.client` preserved. AAB81,043,703 bytes SHA256
`a1993e5818ade4b37805cf6317438b3206dbf9f750b8648bac9d58ae33a49c24`;
APK83,992,474 bytes SHA256
`21e8f1dcff253101cc43c9f81adbf137d5418073c04f4332366b8df5663f480c`.
Actual AAB/APK upload certificate matches existing protected signing key. Official
bundletool1.18.3 validate exit0, ZIP integrity, APK v2 signature/16KB zipalign and
eight 64-bit libraries' static ELF alignment passed. Jarsigner entry-order,
self-signed/no-timestamp warnings remain documented. No generated split/install,
16KB runtime or Play validation claim. ADB enumerated zero devices.

Artifacts/logs/inventories: `D:/PlaySpotReleaseDelivery/20261102/feature-gates-764d40f9`;
earlier files retained. Sanitized `rc-android-artifacts-20261102.json`,
`rc-web-artifacts-20261102.json` and `rc-feature-source-preflight-20261102.json`
are in the existing evidence directory. Preflight deliberately exits1/HOLD:
two historical duplicate migration versions and no independently verified hosted
baseline/recovery. No new collision or historical migration rewrite. CI not run.

**GO local RC stabilization; HOLD accepted feature/public RC/Production/Play.**
These loopback artifacts are for local acceptance, never the owner's final real
application deliverable. Exact remaining steps, commands and policy checklist:
[RELEASE_CANDIDATE_GATES_20261102.md](audits/RELEASE_CANDIDATE_GATES_20261102.md).
**Next:** authorized physical-device + interactive operational Dashboard acceptance
of this frozen source, fixing reproduced release regressions only. A public RC
then needs an explicitly authorized reachable compatible isolated backend,
recovery/schema gates, normal application identity/version, policy evidence and
separate Google Play upload authorization. Do not start Bridge or new features.

### Feature gates closed in isolated client/API evidence — 2 November

Committed backend stage `a847effedddd7e80b96c35b3f0d067fe6e7b27f5` and Dashboard
stage `139ef002f5bdaf407c61962bc51591f8a68b9310`. Mobile postpay changes are committed
at `764d40f98b389d8b46f37eee14e94aaa5bfeb22d`; no source is merged to dev/main
or delivered remotely. All earlier owner changes/branches/worktrees are retained.

Preserved branch-security `6393167f`, Open Time backend `833bc9b0` and Dashboard
Open Time client `5390632a`. New no-deposit stage is tested locally, not deployed:
server quote explicitly declares payment_after_play_allowed, booking stores an
immutable agreement, Mobile confirms without inventing transfer proof, and an
authorized cashier starts/completes without collection. A narrow additive final
transfer RPC requires completed agreed no-deposit activity, zero prior collection,
own open shift, actual-funds attestation and a matching amount/operation receipt.
It atomically writes payment + shift + movement; missing or conflicting receipt
cannot mean success. Mixed/partial/historical transfer records fail closed for
reconciliation; existing verified deposit + canonical cash remains supported.

New forward-only order after the Open Time migration:
20261102162848_no_deposit_activity_settlement.sql ->
20261102170051_activity_booking_operational_fields.sql ->
20261102173103_booking_page_canonical_columns.sql.
All applied only to the preserved isolated stack; no hosted/migration-ledger repair.
The last change fixes an ACTUALLY reproduced paginated Dashboard read error:
bookings.user_email/voucher_discount/voucher_code do not exist. Use profile email,
canonical applied_voucher_code and nullable unavailable voucher-only discount;
never mislabel total discount as a voucher allocation. Existing JSON/signatures,
guards, pagination and booking/financial rules are retained.

**Actual checks:** 31 rollback-only no-deposit PG groups; combined installed-schema
regression 28 pricing +13 finance/refund +14 branch authorization +19 Open Time.
19/5 Open Time PG/API evidence and 14 branch checks above remain distinct test
levels, not summed repeatedly. Actual new Dart client phases: Dashboard owner
configuration -> Mobile quote60/deposit0/confirmation/retry -> Dashboard operational
page/live read/start/retry/complete/final transfer with lost ACK -> Mobile history.
Four independent SQL/concurrent API groups confirm total60, commission9, net51,
one payment/movement/shift; distinct simultaneous operations yield one success,
one55000, winning receipt replays. Synthetic rows retained in a new branch; original
fixtures/accounts remain intact. Refund10 gives net50/commission7.50; electronic
reversal is separate from gross shift collections and does not spend cash drawer.

Mobile focused regression46 passed, including actual postpay button taps in ar/en
without a transfer sheet, stale quote, holds, discovery and history. Dashboard45
focused tests passed. Full final analysis clean in both; format727/1149 unchanged.
Reports: existing evidence directory, *combined-20261102.json,
no-deposit-activity-20261102.json and postpay-*-20261102.json. Current walkthrough
and source map remain ACTIVITY_CLIENT_INTEGRATION_20261102.md; no redesign.

Canonical rooms already has ONE nullable scalar device_type/equipment configuration
per primary-key room, not a list of gaming devices. The only station room reference
is tournament_stations (tournament allocation, not a second hardware inventory).
Preserved that server model and legitimate no-device rooms; no duplicate entities,
invented device count column or device clearing on activity writes. Existing room
save/equipment tests passed. Physical installed hardware is not inferred from SQL.

**Next:** record exact source commits, freeze features and finish combined RC Web/
Android packaging verification. Interactive browser/physical-device acceptance,
public test backend reachability and hosted recovery/compatibility remain gates.
No CI, actual bank transfer, hosted compatibility or UI acceptance claim. Production
HOLD; no hosted connections, push, deployment, main/store changes.

RC packaging source checkpoint: Mobile `764d40f98b389d8b46f37eee14e94aaa5bfeb22d`,
Dashboard `139ef002`; both final release Web builds passed (147.3s/133.9s), signed
local AAB and APK passed compilation. Original artifacts are preserved in
D:/PlaySpotReleaseDelivery/20261102/feature-gates-764d40f9, explicitly LOCAL-ONLY.
Actual APK manifest/signer: com.playspot.client.local,1.0.0+1,min24/target36/compile37,
upload cert f3092ce67a6e3102eabe68c9ba9271789f88c5ef92b92b4a45ea142d7cd85b83;
APK v2 verified, zipalign16KB exit0. No install/store acceptance claimed.
Packaging revealed five advertising permissions injected by facebook-core18.1.3,
despite existing disabled Facebook advertiser collection and no app advertising
API use. A bounded manifest-only fix removes those merged permissions; no identity,
OAuth/deposit/billing/dependency changes. Rebuild and inspect merged artifacts
before claiming that privacy gate passed. AAB JarFile signature verifies, with
self-signed upload-cert/no timestamp and JarInputStream ordering warnings; bundle
validation remains pending, do not hide warnings or claim a Play-ready AAB.

### Feature-gate continuation — branch cashier isolation, 2 November

**Completed next stage — activity Open Time:** forward-only
`20261102153154_activity_open_time_contract.sql` reuses the canonical start engine
via a private shared implementation; legacy four-argument RPC remains compatible.
New activity start validates active account, branch permissions, assigned/enabled
activity and optional rate revision, persists an immutable rate/policy snapshot and
actor/operation receipt, and shares the existing occupancy/hold protections.
Confirmed cash-trigger defect fixed: authorized running Open Time walk-ins were
silently rewritten to pending even though the RPC reported running. Fixed reservation
cash policy remains unchanged. Close now stores the actual server end_time as well
as open_time_closed_at, and starts retain timestamp precision for adjacent sessions.
Ending never collects; collection remains the canonical atomic checkout.

**19** rollback-only PG groups passed, including 100 base / activity60 / changed80,
31 elapsed ->45 billable at agreed60 plus addons12 ->57 due, duplicate close/cash
replay, payment/movement/commission/shift equality, immutable snapshots, stale
revision, disabled/banned/unauthorized cases, custom/percentage modes, maximum cap
and legacy start. Only this reviewed migration was then applied locally. **5** real
GoTrue/concurrent PostgREST groups passed on a separate synthetic lounge: same-op
one booking, different-activity one winner, actual in_progress trigger state, close
unpaid, zero movements/payments. New synthetic rows are preserved. Reports are
`activity-open-time-20261102.json` and `activity-open-time-concurrency-20261102.json`
under the existing evidence directory. Failed test attempts were corrected before
the passing reports; they do not count as passing cases.

Dashboard operational OpenTimeSessionDialog now loads canonical rates and carries
activity/revision through Cubit/repository/data source, with durable safe retries,
legacy normal-room option and validated receipt. **15** targeted response/pricing
widget tests passed; targeted analysis passed clean. Final combined builds and
interactive browser/device acceptance remain pending. Branch permission source is
`6393167f`; no dev/main refs, hosted services or remotes were changed.

**Current next action:** no-deposit booking/session conversion safety and essential
Dashboard start eligibility after verified partial deposits, followed by combined
regression/RC artifacts. Do not infer feature completion from the fixed-booking API
journey or these isolated tests. Production remains HOLD.

Preserved Mobile `ea7a858e`, Dashboard `44a5b149`, both dev refs, all other
worktrees and the owner's original dirty files. New forward-only migration
`20261102153150_branch_scoped_staff_permission_uniqueness.sql` removes only the
obsolete UNIQUE(user_id, permission_key), retaining the existing authoritative
UNIQUE(user_id, lounge_id, permission_key) and all data. Existing audited owner
writer and Dashboard explicit branch read are unchanged. Permission role lookup
also rejects banned/deleted Auth accounts with otherwise valid JWT claims.

`tooling/dev-stack/branch-permission-contract.mjs` passed **14** isolated PG17.11
authorization groups, including independent branch grants/denials, secondary
membership revocation, profile inactive/blocked, Auth ban/deletion, no identity,
owner foreign-branch denial, self-grant/direct-DML denial and exact preservation
of existing permission rows. Synthetic data rolled back; only the reviewed new
migration was then committed to the dedicated local database. Report:
`audits/evidence/dev-consolidation-20261031/branch-permissions-20261102.json`.
This is database authorization evidence, not interactive multi-branch UI acceptance.

**Current next action:** complete activity Open Time pricing/snapshots and safe
no-deposit session conversion, then combined client/RC verification. The previous
manual-acceptance-only next action below is superseded by this owner-approved gate
work. Production HOLD; no hosted access, pushes, deploys or store uploads.

### Latest connected stage — activity discovery, deposit and both clients, 2 November

Preserved read-contract commit `81ca0bf4` and all earlier work. Backend follow-up
adds activity-sensitive discovery prices and verified partial-deposit session start,
with required activity deposits protected from cash bypass. Two new uniquely versioned
migrations only; applied solely to preserved isolated local 56821/56822. Existing
historical duplicate versions remain untouched. 28 installed-schema PostgreSQL groups
passed again after the deposit guard; the 10 focused financial/discovery groups and
original six concurrency groups are distinct evidence, not inflated suite counts.

Actual Dashboard owner data source/repository configured 100 base / cards 60 in all
three modes without changing equipment. Actual Mobile Auth/data sources/repository
quoted 60/deposit 12, created one booking on retry, uploaded/attached a synthetic proof,
and read the agreed snapshot. Actual Dashboard changed cards to 80; Mobile rejected
stale 60, obtained 80/deposit 16, and retained the earlier booking at 60. Actual cashier
data source rejected unverified start, verified synthetic deposit 12, started session,
completed via canonical RPC and collected remaining 48 despite deliberately lost ACK.
Independent read-only SQL: one booking, two movements and shift entries, aggregate
payment 60, commission 9, lounge net 51. Actual Mobile history retained activity/rate.
No real bank transfer, interactive UI/device or hosted compatibility is claimed.

Full implementation, exact command phases, sanitized reports and limits:
[audits/ACTIVITY_CLIENT_INTEGRATION_20261102.md](audits/ACTIVITY_CLIENT_INTEGRATION_20261102.md).
Backend follow-up source: `4b29fee1`; Dashboard `codex/activity-pricing-controls-20261102`
source `44a5b149` above preserved local dev `b3493691`. Dashboard tree is clean.
Mobile source `fedc02841739af5669678d585d0586feee83e3de` is preserved above `4b29fee1`; original local
dev `8d3d9e64` and original dirty D:/playspot_V2 remain untouched. No push or merge.

Client checks: Mobile 37 focused unit/widget tests passed (17 checkout/model/rebook,
18 room/discovery/selection contracts, 2 real AR/EN translation widgets at 360px/1.6).
The selector uses the current single/multi server catalogue rate, not always single.
Dashboard 11 focused room tests passed; six pricing tests reran with real AR/EN
translations. All actual opt-in local client phases and independent ledger assertions
passed. Full Mobile analysis passed clean; Dashboard full analysis exited 0 with one
test-only braces info subsequently fixed, final targeted analysis clean. Both main
release Web builds passed (existing optional Wasm warnings). Final Mobile UI-rate analysis and Web build passed; signed Android local compile
also passed, with artifact/manifest verification in the final checkpoint below.
RC financial stabilization: installed-schema activity probe expanded to 13 groups,
all passed with rollback-only synthetic data. Refund approval alone creates no return;
actual synthetic refund/replay yields one reversal; activity snapshot, payments,
commission and shift net remain consistent. Evidence is the new activity-refund JSON.
No broad unchanged suites were rerun. No CI, browser/device interaction, hosted or
store acceptance is claimed.
Runtime resumed only after registry/data-root identity checks; no reset/reseed. Original
40-station fixture/account credentials retained; separate synthetic activity branch
cashier avoids the independently confirmed global user/permission uniqueness defect.

**Next:** RC stability and manual authenticated browser/device acceptance against
the preserved isolated backend; combined client source/compile checkpoint is complete. Do not repeat preview setup or the
unchanged broad financial suites. Activity-specific Open Time, multi-branch permission
uniqueness and broader no-deposit non-cash settlement remain explicit limits.
Production HOLD, no hosted access, push, deploy, main or store upload.

**Final local preservation / RC compile checkpoint:** functional Mobile runtime source
`fedc02841739af5669678d585d0586feee83e3de`, backend `4b29fee1`, refund regression
`ee7a6a39`, final build evidence `ed8d7746`; Dashboard `44a5b149733e8fc08c5b4b0972a4d4742e41e368`. Both review
worktrees are clean after the final evidence commit; dev refs unchanged. Original
D:/playspot_V2 still retains its owner's dirty AGENTS.md and handover. Ancestry checks
confirm launcher `28452157`, consolidation `551cef3b`, discovery `184a6764` retained.

Final Mobile formatting/analysis clean and main Web release build passed (157.9s)
after the single/multi preview correction. Dashboard main Web release build passed
(105.3s); final targeted analysis and formatting clean. No CI/push occurred.
Signed local Android release compile passed (134.9s final run); apksigner verification
succeeded with the existing upload certificate, not debug signing. APK manifest:
`com.playspot.client.local`, version1.0.0/code1, min24/target36, Firebase auto-provider
disabled, no debuggable flag. This is intentionally LOCAL TEST ONLY; established
store identity remains `com.playspot.client`. No Production AAB was rebuilt or run.
Artifact: `D:/PlaySpotReleaseDelivery/20261102/PlaySpot-1.0.0+1-activity-fedc0284-LOCAL-ONLY.apk`.
SHA256 `8E93B90285F4F7E32A2DDDDA38A002ABCDD118754725C985DC82969D57A13C40`.
Exact metadata/warnings: activity-rc-builds-20261102.json in the evidence directory.
No device installation or runtime acceptance. Optional Wasm, existing Cupertino font
and future Kotlin plugin warnings remain recorded; dependencies were not upgraded.

**Smallest remaining acceptance step:** use a supported manual/browser/device session
against the SAME isolated backend, owner configuration → customer booking → cashier
verification/settlement, inspect translated layouts/errors and real native interactions.
For Android USB testing, explicitly select the target device and reverse tcp56821 to
the host before launch; do not replace config with a hosted URL. This was documented,
not executed. Then resolve the separately recorded multi-branch permission and
no-deposit non-cash/Open Time gates in bounded changes. No blocked Edge/UI-controller
retry or hosted rollout is authorized by successful local compilation.

### Latest coherent stage — canonical activity-priced booking, 1 November

Recovery on 2 November: actual branch/HEAD remains `45b35efd`; the nine unfinished
Mobile client edits were preserved, including an external recovery patch at
`D:/PlaySpotIsolated20261030/activity-client-recovery-20261102.patch`. They referenced
not-yet-created widgets/models/strings and were NOT analyzed or declared working.
Dashboard dev remains clean at `b3493691`. No worktree was reset or overwritten.
The previously unrecorded migration `20261101160145_room_activity_pricing_read_contract.sql`
and its local probe/report are recovered in the following read-contract commit.
Its current SHA-256 matches the recorded local application exactly:
`a923b7a4f54720d4100f37bea09b4fd0d77759e48ec30a7de40abd1a6c60f813`.
Six actual local PostgreSQL groups passed previously: owner/customer visibility,
disabled activity filtering, real catalogue metadata, inactive and unauthenticated
denial. It was applied only to the existing isolated local stack. This adds the
actual client read contract, not completed frontend or interactive UI acceptance.

Mobile/backend review branch `codex/activity-rate-contract-20261101` now contains
implementation `58c967bb` above preserved `3a20a2ff` / `94f2d4d0`; local dev remains
`8d3d9e64`, Dashboard dev `b3493691`. No remote inspection/push or hosted access.
New forward-only migration `20261101154501_activity_booking_price_contract.sql`
extends the existing interval, quote, creation, clamp and extension contracts.
Optional `activity_id` + server-issued `activity_quote_id` retain public signatures.
The server persists/recompares the entire actor/hold-bound quote, rejects stale
pricing, returns the same booking on identical retries, and stores immutable
activity/rate/deposit policy in the canonical booking snapshot. No equipment fields,
historical migrations or financial writer contracts were replaced.

**Actual evidence:** 28 rollback-only PostgreSQL 17.11 groups passed on the preserved
isolated stack; actual booking 60, deposit 12, subsequent rate 80 leaves booking 60,
fresh/stale quote behavior, peak/promotion/clamp/deposit agreement, legacy no-activity
booking and authorization/ACL/RLS checks. Six separate real GoTrue/PostgREST groups
passed, including simultaneous duplicate confirmation and cross-activity occupancy
races. The real moderation RPC exposed unsupported notification types; corrected to
`booking_status` with the event retained in metadata and retested successfully.
The two reviewed activity migrations were applied only to local 56821/56822,
atomically, with no migration-ledger writes; source hashes are preserved.

Read [the focused contract evidence](audits/ACTIVITY_BOOKING_CONTRACT_20261101.md)
and its three sanitized JSON reports. The dedicated WSL daemon/relay was resumed
without reset/reseed; nine services and loopback/internal-network checks passed.
No hosted connection, Edge retry, push, deployment or main change occurred.

**Next stage:** owner pricing configuration/read contract in Dashboard and Mobile
activity selection, quote-token confirmation, deposit and agreed-price details.
The whole customer feature is NOT finished or UI-accepted. Explicit activity
selection for Open Time remains fail-closed; legacy Open Time is retained.
Production HOLD: backup, hosted compatibility, historical migration collisions,
full financial/interactive acceptance and release ordering remain independent gates.

### Product, architecture and durable decisions

PlaySpot connects Egyptian gaming-lounge customers with booking/session services.
Mobile handles discovery, bookings, customer payments/proofs and active sessions;
Dashboard handles stations, sessions, cashier collections, staff, shifts, inventory,
audit and owner operations. Canonical Supabase migrations/functions belong to Mobile.
Both clients use the same server-owned price/lifecycle/authorization/ledger contract:
widget → state/Cubit → domain/repository → datasource/RPC/RLS → canonical response.
Use the [system atlas](PLAYSPOT_SYSTEM_ATLAS.md) for the wider module map; its dated
Draft/deployed claims require current verification.

- Preserve the approved Dashboard baseline. The rejected whole-screen/PanCafe-style
  redesign is not authorized. Equipment-specific original SVG cards, native timers,
  accessible density and RTL/LTR are approved targeted improvements; see Dashboard
  `docs/design/EQUIPMENT_CARDS_20261029.md`. Reuse components for repeated behavior.
- Mobile splash wordmark/tagline retain explicit Orbitron typography across locales.
- Owners control per-branch refund deadline/percentage policy. Cancellation, policy
  eligibility and refund-request approval NEVER imply actual money returned.
- Separate invoice charges, verified collection, session completion, verified returns,
  commissions, shift custody and payouts. Proof upload is not verified collection.
- Atomic checkout and manual returns require canonical receipts, stable operation IDs,
  current scoped permissions, idempotency and ledger reconciliation. Never patch
  client labels to conceal server accounting defects.
- Native operations/Bridge remain simulated until independent fencing, revocation,
  command-expiry/crash-recovery and actual hardware acceptance. No real PC commands.

### Source ownership and evidence levels

| Area | IMPLEMENTED / TESTED | INTEGRATED | DEPLOYED / ACCEPTED |
| --- | --- | --- | --- |
| Mobile/canonical backend | dev `50cc1ce2829704a4fc96c4fb41709e029229f434`; CI [41249481871](https://github.com/salahaldensherief/playspot_V2/actions/runs/41249481871) SUCCESS, including Android build; formatting SUCCESS | Normally pushed and independently confirmed on remote dev; this later continuity update is local only | No hosted migration/deployment; source delivery is not hosted schema or browser acceptance |
| Dashboard consolidation | `a54ad29acd58873d7f34653bacef452b308f59f7` includes `e63e0c82` combo validity and alert-WAV repair | Included in local AND independently verified remote dev `11d0c740341c6aad529e2b9ddb5da86be4f70d8e`; new CI SUCCESS | Actual Preview 7465718043 SUCCESS at the same SHA, production_environment=false; source delivery is not authenticated acceptance |
| Local Storage/Edge | `4e4475a08f4f5c5487274991345b346fdd0cee1e`, branch `fix/local-storage-edge-acceptance-20261031`; actual Storage 11 groups and Deno/Edge 7 groups passed previously | Reviewed source fast-forwarded into Mobile local dev from 46cdfafe; this handover/SQL-verifier commit follows 4e | No hosted changes; Edge currently stopped after WSL restart, so its successful runtime evidence is historical |
| Dashboard cash refunds | `413826ec7239ae46861db016b05a9a0b2cc5ab96`; 27 focused contract/widget tests, 1 real Dashboard repository Auth/RPC journey and independent SQL assertions passed | Current local/remote dev `11d0c740341c6aad529e2b9ddb5da86be4f70d8e`; subsequent guidance-only changes leave runtime/assets/tests/build source byte-identical to 413826ec | Refund writes default OFF; no connected Preview/browser/hosted acceptance |

Current canonical local worktrees (do NOT confuse original dirty recovery checkout):

- Mobile dev: `C:\Users\salah\Documents\Codex\2026-10-21\files-pasted-by-the-user-playspot\acceptance-dev-integration-20261030`.
- Storage/Edge/handover review: same workspace base, `acceptance-storage-edge-20261031`.
- Dashboard dev: `D:\flutter_projects\play_spot_dashboard`.
- Dashboard implementation: same workspace base, `dashboard-refund-integration-20261101`,
  branch `codex/dashboard-refund-integration-20261101`.
- `D:\playspot_V2` remains the owner-dirty recovery checkout on e21cef98. Preserve its
  AGENTS.md and handoff additions byte-for-byte. They contain dated/unverified staging
  claims; do not import them as current verified facts. No destructive Git operation.

### Local runtime, contracts and reproducibility

Existing dedicated WSL `PlaySpotAcceptance20261030`, registry storage
`D:\PlaySpotIsolated20261030\wsl`, daemon ID
`a5425fa1-5622-4997-8e86-a80a06cec53d`, data root `/var/lib/playspot-docker`,
socket `/run/playspot-docker.sock`. Consolidated project
`/opt/playspot-dev-clean-20261031`; sole internal network
`playspot-dev-clean-internal-20261031`; API/DB/Studio/mail
`127.0.0.1:56821/56822/56823/56824`. Nine core services and actual loopback bindings
verified again this task after a WSL/daemon restart. No rebuild/reset/reseed; original
acceptance stack, older failed attempts, volumes, disks and backups preserved.
The optional Edge service is stopped; do not describe it as currently healthy.

Latest local UI task: core verification passed again (nine services, actual loopback
bindings/internal network); GoTrue health HTTP 200. The real saved main Web builds
are now served by the documented canonical local-web-server on Dashboard 51751
and Mobile 51752 with CSP restricted to backend 56821. Both returned HTTP 200;
this is NOT browser-rendered/authenticated evidence. See the current UI report below.
The sole approved UI attempt failed before discovery with node_repl kernel-assets
os error 3. No alternate UI controller was used. Preserved Edge source/image/network
preflight passed, but starting that existing container was rejected before execution
by automatic policy. It remains exited; no 401 smoke or Edge UI check ran.

Follow `tooling/dev-stack/README.md`, start/stop/verify scripts and manifest. The
documented app-only baseline has 16 reviewed dependency-ordered deltas; managed
schemas are NOT blindly restored. Schema checkpoint normalized SHA is
`f072564f9ad289e353ff86855c0c5f16981bf4d4151604e9787161b0664fd11d`.
Notifications use the explicit local marker; no external FCM, mail or hosted callback.
Synthetic accounts/keys remain outside Git in the runtime private directory.
Owner-only account handoff: `D:\PlaySpotIsolated20261030\delivery\consolidated-dev-20261031\SYNTHETIC-LOCAL-ACCOUNTS.txt`.
Never print credentials/status JSON, import production data or replace local config
with a hosted project. Local main Web builds are the actual clients, not acceptance forks.

Canonical refund dependencies include migration `20261027150000` and the forward
`20261031111003_refund_audit_contract.sql` real audit signature correction.
Do not use a seven-argument shim, replay all migrations, assume missing historical
migrations were applied or invent `MIGRATION_LEDGER_RECONCILIATION.md`.
Independent hosted function/schema compatibility and migration-ledger reconciliation
remain UNVERIFIED and out of authorization. No verified full recovery backup exists:
schema-only/Git/source archives do not substitute for a restorable database backup.

### Active boundaries and next priorities

Latest owner directive: **no Production Supabase or hosted Staging access, even reads**;
no hosted migrations/repair, main edits/merges, Draft release PR #92/#88 merges,
Production deployment, store upload or destructive Git/Docker/storage operation.
Vercel investigation is read-only. The owner's project Environments screenshot now
shows **Production → main; Preview → all unassigned Git branches**. This supersedes
the earlier verbal Production=dev report; no Production-branch change is needed
from the shown configuration. Preview has no custom domains. Current Draft release
PRs #92/#88 remain open/Draft, dev → main; no merge occurred.
The owner has now directly verified PROJECT-level variables: all visible Supabase/
PostgreSQL entries are Production-only; no Preview SUPABASE_URL, SUPABASE_ANON_KEY
or NEXT_PUBLIC_SUPABASE_URL is visible. Full build command confirmed:

    git clone https://github.com/flutter/flutter.git --depth 1 -b stable flutter && ./flutter/bin/flutter build web --release

No Supabase/migration/additional deployment command or Dart defines. The latest
instruction lifts the previous hold ONLY for one exact reviewed dev source push/
automatic Preview after a focused fail-closed check. That push was performed for
11d0c740. No Vercel configuration was edited. Further deployment-triggering pushes
are outside this completed one-push delivery unless separately authorized.

No authenticated current Vercel project API/CLI access exists in this session. Read-only GitHub
inspection reconfirmed Preview record 7458201304 for 6113 (31 October).
Latest record labelled Production: 6206651654, fd463731 (1 September), ref is SHA,
`production_environment=false`; this does NOT establish current Production alias,
branch or Preview backend; branch mapping is now established by the supplied
project-settings image instead. No deployed application/hosted backend was opened.
See Dashboard `docs/qa/2026-11-01-canonical-refunds.md` for the specific separation
plan requiring later owner approval and the current unknowns.

Next agent: do not repeat the completed branch/Git/project-variable/full-command
investigation. Owner confirmed repository salahaldensherief/Playspot_dashboard,
Other framework, root ./, output build/web, Build Override enabled and Install/
Development overrides disabled. Source constants read compile-time defines with
empty defaults, no dotenv/JS/process-env bridge. setupInjection throws before
Supabase.initialize and main awaits it before runApp. The confirmed no-defines
build therefore fails closed at startup, even if compilation/deployment succeeds.
Ordinary Vercel variables do not automatically become Flutter dart-defines.
No runtime acceptance was performed to infer this source/control-flow result.

Keep authenticated Preview acceptance BLOCKED until an explicitly selected isolated,
compatible backend and reviewed public build-time configuration are authorized.
Do not put Production/Staging credentials or a service-role key into Preview.
Preserve the missing-config guard; no settings change or backend connection is
authorized by source delivery. Preserve all existing runtime/recovery assets.
Continuation starting-state check (1 November): Mobile local dev was
`11b5f7e1836fc5d0e3cde17014081fa7e2e86ba5`, Dashboard local dev remains
`11d0c740341c6aad529e2b9ddb5da86be4f70d8e`; both working trees were clean.
The dedicated WSL distro and Docker Desktop both report Stopped. Loopback HTTP
checks for apps 51751/51752 and Auth 56821 failed; prior successful responses and
three-account authentication are historical evidence, not current availability.
Both saved main.dart.js hashes still match the recorded artifacts.
Offline Docker metadata then confirmed Edge restart policy `no`. After checking
the dedicated distro BasePath and exact saved daemon/relay source, restarted only
the documented dedicated daemon and consolidated relay; Docker Desktop stayed off.
Daemon ID/data-root match the recorded identity. Nine consolidated core services,
internal network and actual loopback bindings passed verify.ps1; Auth health and
both main-build app roots returned HTTP 200. App CSP still permits only local API
56821. Edge remains exited: the previously denied start was NOT retried or bypassed.
No password reset, hosted access, database initialization/reset/reseed or app rebuild.
The credential file remains the existing owner handoff; passwords were not reread.

Current owner priority supersedes the following older UI next step: focused backend
security/forward-only preparation. The new live-read security delta was explicitly
authorized for isolated local application and tests only, and is now complete there.
No UI/browser troubleshooting, Edge retry, hosted access, historical replay/repair,
main edit, push or deploy. Follow [the actionable backend plan](audits/BACKEND_FORWARD_RELEASE_PLAN_20261101.md).
Live-read consumer field alignment is now implemented and applied locally; see the
stage record below. Current next bounded feature stage: room-assigned activity/game
discovery, followed by server-authoritative flexible pricing. Reuse existing
activity_types/room_activities and room-save/discovery contracts; do not duplicate
them or invent unsupported device multiplicity. Recovery/effective hosted
compatibility remain blocked on separate authorization and evidence.

Deferred UI gate: [the exact local UI matrix/manual checklist](audits/LOCAL_UI_ACCEPTANCE_20261101.md)
using the two prepared real main builds, or resume an approved UI attempt only after
the external tooling issue is resolved. Do not repeat initialization troubleshooting
or bypass policy. Dashboard's prepared LOCAL refund test artifact explicitly carries
the earlier temporary test opt-in; release/source/hosted defaults remain OFF.
No new UI login/booking/collection/refund was executed. Android emulator and
physical-device acceptance remain NOT TESTED. Edge-dependent flows remain blocked
by the restart rejection. Keep prior API/CI results separate from new UI evidence.
For release planning use [the evidence-classified Production gap report](audits/PRODUCTION_COMPATIBILITY_GAP_20261101.md).
Do not repeat backup searches or infer hosted deployment from Git.
Review the observed completed-fixed-booking capacity-period conflict separately:
repeat tests now select unused synthetic stations, preserving previous reservations;
no booking-conflict business rule was weakened.

## Draft stage — 1 November 2026: activity rate configuration foundation

Owner explicitly requires the full tested 100/60/80 quotation-and-booking
milestone; it remains **INCOMPLETE**, not a release or frontend integration.
Preserved dev and all commits through `8d3d9e64`. New local review branch
`codex/activity-rate-contract-20261101` contains source commit
`3a20a2ffba4d651ea73a9ce8cb49055f3140656d` and forward migration
`20261101150330_room_activity_rate_configuration.sql`. It has not been merged,
applied persistently, pushed, or added to the local baseline manifest.

The draft adds private room/activity configuration with unified, activity_specific
and mixed modes, owner-scoped configuration with a locked room and active-account
checks, explicit enabled flags and minor-unit overrides. The private helper resolves
only a base tariff; it does NOT replace the existing interval engine and is not
called by quotation, create, the price clamp or Open Time. Owner configuration
requires all currently assigned activities in the payload and locks the same room
row used by room save; direct API table privileges are revoked. Review the behavior
for newly assigned activities and all legacy callers before any integration.

Real local PostgreSQL 17.11 rollback-only fixture tests passed configuration modes,
base 100, explicit 60/80 base-rate resolution, mixed fallback, disabled activity,
missing required rate, customer denial, wrong-branch owner denial and inactive owner.
Evidence: `docs/audits/evidence/dev-consolidation-20261031/activity-rate-configuration-20261101.json`.
The configuration migration and all synthetic records were rolled back. These are
base-rate helper results, NOT quotation, booking, deposits, immutable snapshots,
financial reconciliation, concurrency or a completed 100/60/80 booking scenario.

Next integrate activity identity and rate revision into the existing interval
engine and canonical quote/create/price-clamp in one reviewed transaction. Explicitly
reject stale quotes, preserve prior snapshots, handle promotion segments and Open
Time, and prove 100/60/80 including deposit, cross-activity concurrency, legacy and
financial invariants before enabling any frontend. Device-count enforcement remains
unimplemented. No hosted access/push/deploy/Production migration; release HOLD.

## Continuation — 1 November 2026: activity-pricing contract investigation

Owner requires the working 100/60/80 activity-priced booking milestone before a
routine progress report; it remains NOT IMPLEMENTED / NOT TESTED. Read-only queries
against the marked local 56822 PostgreSQL showed that the effective
build_my_booking_checkout_quote, price_room_interval, create_my_booking_checkout
and fn_validate_and_clamp_booking_price do not reference activity_id or
activity_type_id. The quote and price clamp call the existing interval pricing
engine; only the clamp writes pricing_snapshot. The local rooms table has
device_type and pricing_model; room_activities has activity_type_id; bookings has
existing pricing snapshots but no activity field. This proves a new activity field
cannot be safely sent and assumed to affect the current quote or persisted booking.
These are isolated local observations, not hosted compatibility evidence.

No migration, source implementation, money movement, backend mutation, hosted
access, push or deploy occurred in this continuation. Next implement a reviewed
single-source pricing extension through the existing interval engine, quote, create
and price-clamp/snapshot boundaries, with room-level locking and legacy compatibility;
then execute the specified 100/60/80, deposits, disabled/unauthorized, concurrency and
legacy tests before reporting the requested milestone. Determine how device_type
represents one gaming device without conflating it with controllers/activities.
Full feature, frontends and RC remain incomplete; Production remains HOLD.

## Stage record — 1 November 2026: server-side partial room-save safety

Mobile/backend local `7935aec230a6a1e14a1749d12803df541757fd18` adds the uniquely
versioned `20261101145645_room_partial_save_preserves_equipment.sql`, applied only
to the existing marked synthetic PostgreSQL 17.11 stack. In the existing authorized
save_lounge_room_v2, a partial update overlays explicit payload keys on the locked
existing row after the existing branch/authorization checks. Missing equipment,
status and pricing fields retain their existing values; explicit false equipment
flags still remove equipment as the existing contract specifies. Unknown function
preimage/security context fails closed; signature, owner and ACL remain unchanged.

Local transaction-only synthetic tests reproduced the old partial-save data loss,
then passed equipment/rate preservation, intentional removal, denied customer,
wrong branch, inactive owner, idempotency and metadata/ACL checks; test edits were
rolled back and only the reviewed new function delta remains locally. Reports:
`docs/audits/evidence/dev-consolidation-20261031/room-partial-save-20261101.json`
and `room-partial-save-20261101-postapply.json`. Local manifest now has 17 deltas.
No hosted access, migration ledger repair, push or deploy. No quote/booking activity
pricing has been implemented in this stage; this is not the requested vertical-slice
milestone. Next implement/test authoritative activity-rate configuration and the
canonical quotation/create + immutable-snapshot integration, followed by both clients.
The 100/60/80, deposit and cross-activity concurrency acceptance remains NOT TESTED.

## Stage record — 1 November 2026: protect room equipment during activity edits

Dashboard local `b3493691cb0bb6a1905e288f043e775835ea3d9e` addresses a confirmed
cross-layer problem: save_lounge_room_v2 clears screen/controller fields when the
corresponding requirement flag is false. The previous Dashboard preservation of
hidden values was insufficient because changing selected activities could set that
flag false. The room dialog now retains already-configured equipment requirements
when activities change; new non-gaming rooms may still have no gaming equipment.
Focused tests **5/5** passed, targeted Dart analysis and format passed. The tests
cover the UI decision and selector; they are not server integration or UI E2E.
This is not backend enforcement of the one-device invariant; other clients can
still submit a false equipment flag. No backend or financial mutation in this stage.

The requested full vertical slice remains incomplete: next implement an authorized
and server-enforced room/activity/rate contract, thread selected activity and
authoritative price through the existing quote/create trigger and snapshot path,
then integrate Dashboard/Mobile and test 100/60 -> 80, deposit, disabled activity,
cross-branch denial, concurrent room conflicts, legacy clients and financial ledgers.
No hosted connection, push, deployment or main change. Production stays HOLD.

## Stage record — 1 November 2026: approved home activity entry

Owner confirmed feature completion comes before release-candidate stabilization and
Bridge work. Mobile local dev `184a6764cb7df1adb48d3c83bf2c4f2977b7719e` changes
the existing Home activity-section heading to the approved Arabic/English question
and falls back to the available localized category name if the preferred name is
empty. Existing category IDs, filters and navigation are unchanged. Focused category
model tests **3/3 passed**, targeted Dart analysis passed, locale JSON parses and
diff check passed. No actual browser/device acceptance, backend/pricing change,
hosted request, push or deploy. This is NOT a completed customer journey.

Next continue Phase 1 without another prompt: enforce the one-device invariant
using an inspected room/equipment contract, implement authorized room activity
pricing, integrate selection with server quote/create and immutable snapshots, then
Dashboard/Mobile flows and isolated concurrency/financial tests. Room resource_type
and resource_attributes exist, but an independently verified gaming-device count
contract has not yet been established. Preserve existing non-gaming rooms, prices,
financial ledgers, permissions and historical migrations. Do not start Phase 2 or
Bridge before feature completion; Production remains HOLD.

## Task record — 1 November 2026: activity editing and approved customer UX direction

Dashboard local dev `d60498d37f0cf2406737a7e9b6499e713b9a570f` preserves an
existing room's pricing model and multi-rate input when activity selection changes;
hidden controller count, screen size and extra-controller rate are no longer
silently reset. Creation retains previous inferred behavior. Focused tests **4/4**
passed; targeted Dart analysis of the changed dialog/helper/test and the previously
interrupted Flutter analysis completed with no issues. Selector widget tests use
untranslated-key fixture fallback. No authenticated UI or financial E2E occurred.

Owner-approved customer direction: use the existing Home for activity/game/lounges
search and a prominent activity section; results show matching eligible rooms and
authoritative activity-specific starting rates; existing lounge/room details show
each room's equipment and assignments; existing booking flow carries activity to
server quote and deposit, confirmation, details and session history. Keep Arabic/
English, accessibility, existing PlaySpot UI and legacy booking without mandatory
activity selection. This is a walkthrough, NOT implemented customer-facing UI.

Priority remains implementing coordinated one-device validation, authoritative
unified/activity-specific/mixed rates, booking eligibility, price snapshots,
Dashboard and Mobile flows, and concurrency/financial tests. Existing pricing
trigger freezes fixed-session snapshots on non-schedule updates; avoid a parallel
client-side pricing path or changing historical bookings. No local backend change,
hosted access, push or deployment this task. Production remains HOLD.

## Task record — 1 November 2026: principal engineer policy and room device preservation

The owner's permanent directive is preserved verbatim in
`docs/PLAYSPOT_PRINCIPAL_ENGINEER_DIRECTIVE.md`; both repositories' AGENTS.md now
reference it without deleting or weakening existing rules. Production, hosted
Staging, push, deployment, main and store boundaries remain in force.

Dashboard local dev `b5dcf3c1eed80356a4ae6d9c8bb2e331bbe58921` fixes a confirmed
activity-edit defect: the dialog previously inferred resource_type from selected
activity categories and could replace an existing console/PC with `mixed`. It now
retains the existing nonempty device type; creation keeps the old category fallback.
Focused Flutter tests: **3/3 passed**, including existing LTR/RTL activity selector
cases (localization fixture emits untranslated-key warnings). Targeted analysis was
started but did not complete and was interrupted; do not claim an analysis pass.
No hosted access, migration, push, deployment, or real device operation occurred.

This focused client fix does NOT enforce one device per room on the backend and
does not implement per-activity prices, selected-activity booking validation,
pricing snapshots or the complete feature. Next: inspect the current room-save and
quote/create/session contracts and implement those coordinated server-authoritative
rules with authorization, concurrency, legacy compatibility and financial tests;
continue across both clients. The dialog also derives pricingModel and equipment
flags from selected activities; review their impact before changing them. Keep
Production HOLD and preserve all work.

## Stage record — 1 November 2026: room activities/game discovery stage 1

Preceding field alignment source is 350d4ae32faee589622a01d86164cb985c4661e7;
Dashboard consumer tests bf921c60 (5/5). New activity feature source:
Mobile/backend **640e7dfd78fa2e7ce9b0d2d7a5752c6c8a520168** and Dashboard
**76165899d2791c8bbf1be45c06c6e91712c8efb8**, both local dev only.

Reuse activity_types/room_activities. New delta 20261101140141 searches assigned
game/activity names/labels on active eligible rooms, preserving invoker/RLS and
existing discovery/financial contracts. Applied only locally. Actual PG17.11
**7/7 cases passed**; fixture catalogue/assignments/status changes rolled back.
Mobile now fails visibly on filtered room RPC errors instead of dropping activity
selection via unfiltered fallback; **13/13 focused tests passed** (5 new +8 existing).
Dashboard actual room edit uses a reusable searchable activity selector, retaining
hidden assignments; **2/2 LTR/RTL widget tests passed**. Targeted analysis no issues;
format/syntax/diff checks passed. Existing localization keys reused; widget fixture
uses key fallback, not rendered locale acceptance. Source-preflight tests **3/3**.

No dependency upgrade: offline enforce-lockfile dependency preparation left lock/
pubspec unchanged. Seven generated registrants were line-ending-only differences;
bytes backed up in D:/PlaySpotIsolated20261030/delivery/generated-registrants-20261101-offline-pub-get
before restoring their verified starting line endings. No user change discarded.

[Exact commands, evidence and next-stage boundaries](audits/ROOM_ACTIVITY_DISCOVERY_STAGE1_20261101.md).
Manifest now has 16 deltas; no new bootstrap/rebuild/hosted access/push/deploy/main
change or UI automation. Served saved builds are older than these source changes.
Next stage: one gaming device per room validation + owner-controlled activity rate
modes, then carry selected activity through authoritative quote/create and immutable
session pricing snapshots with backward-compatible legacy paths. Those features,
full game administration and authenticated UI acceptance are NOT delivered yet.
Do not equate discoverability with a booking, rate guarantee or collection. Existing
payments/refunds/availability and approved UI design remain protected. Release HOLD.

## Stage record — 1 November 2026: live booking consumer fields

New forward migration 20261101135552_live_booking_consumer_fields.sql adds the
actual Dashboard-consumed date, UTC schedule, payment status/method, Open Time
flag/start/close/snapshot, checked_in_at and canteen note. The hardened auth prefix,
function identity/owner/ACL and all preexisting financial values remain unchanged;
only two fingerprinted reviewed projection preimages are accepted. No historical
migration replay. The old source COALESCE(start_at,date+time) failed locally because
effective start_at is time; the new read derives schedule from canonical date/time
with explicit lounge timezone and overnight rollover. No schema-column coercion.

Applied only this new delta to synthetic PostgreSQL 17.11 on 56822; local manifest
now has 15 deltas. Field/legacy-value/UTC/overnight/note/idempotency checks passed,
plus disabled-owner and customer denial; the full existing auth prefix/metadata
is compared rather than repeating a security audit. Synthetic changes rolled back.
Evidence: live-read-fields-20261101.json and -postapply.json in the existing evidence
directory. Dashboard consumer tests **5/5 passed**, commit
bf921c60ed628d1d42dc8c7086ab497d9fe14c39 (test-only). No UI/hosted access, financial
collection, push or deployment. Next: begin the bounded activities/discovery stage;
flexible activity pricing is not yet implemented or enabled. Release HOLD.

## Task record — 1 November 2026: focused live-read owner authorization fix

Implementation commit `ef83a85d00e90d618040115a272deb0751d1216c`, local dev only;
preserves 28452157 and 551cef3b. New unique migration
`20261101133717_live_bookings_active_actor_guard.sql`; no historical rename/edit or
replay, no changes to the two original duplicate identities. Local manifest now
includes the fourteenth delta, without changing baseline/checkpoint or rebuilding.

Reproduced an inactive owner retrieving a real rollback-only synthetic booking.
SECURITY DEFINER owner path bypassed active-account checks and the old local
baseline retained PUBLIC execution. New guard requires active profile/Auth identity,
rejects Auth ban/soft deletion with retained claims, requires canonical lounge scope
and explicitly true read/owner/admin authorization. Anonymous/PUBLIC execution is
revoked; established authenticated/backend grants retained. No identity-less
service-role bypass. Query projection/result, input/return identity, OID, owner and
empty search_path preserved; no financial or lifecycle business change.

Final isolated PostgreSQL 17.11 tests: **23/23 (6 allowed, 17 denied)**, repeated
successfully after final local application. Fixture lounge/booking, session start,
profile/Auth/membership/permission changes rolled back; only the reviewed new
function/ACL change remains. Early 15/20-case draft evidence is retained and
explicitly superseded by final 23-case reports. No hosted state was inferred.

Dashboard focused active_sessions_read_contract_test: **4/4 passed**, mocked RPC
payload/error behavior only; source unchanged at 11d0c740. Source preflight **3/3**,
syntax and diff checks passed. Release check still **exit 1 / HOLD**. Additions are
now 100 (99 previous + new delta), not a hosted missing-migration count. No CI
claim or push. [Implementation/evidence/commands](audits/LIVE_BOOKINGS_ACTIVE_ACTOR_20261101.md).

Remaining P0: no verified recovery backup/effective hosted baseline. Historical
version ambiguity and full live-read projection/hosted/client compatibility remain
open. No Production/Staging request, main change, deployment, Edge restart or UI
testing. Next action is the focused projection/parser compatibility task above,
then the already documented recovery and forward-only integration gates.

## Task record — 1 November 2026: backend consolidation and forward-only release preparation

Preserved Mobile launcher/handover commit 28452157; clean starting dev, Dashboard
unchanged at 11d0c740. Reused Production gap/recovery evidence. Offline preflight
fingerprinted 116 historical SQL files; main 34e0366e -> reviewed HEAD contains
99 additions and no modified/deleted migrations. Duplicate identities are exactly
20260927000010 (holds/referral) and 20261021120000 (extension/live reads): independent
declared functions, not interchangeable migrations. No historical rename/repair.

Implemented tooling/release/backend-source-preflight.mjs with no network/DB/CLI
access. It inventories source hashes and collisions; --check intentionally exits
1/HOLD because source alone cannot prove a recoverable hosted release. Three
focused Node tests passed; syntax and diff checks recorded with the local commit.
The JSON evidence pins pre-change HEAD 28452157, whose migration source is unchanged.
No CI claim: no push was performed.

Found additional P1 in latest get_live_bookings_with_items source: direct owner
authorization lacks active/banned actor validation, while the adjacent admin read
uses require_active_booking_actor. Old fixture lacks that actor-state scenario.
This is source-confirmed, not a tested hosted exploit or an implemented SQL fix.

[Backend plan](audits/BACKEND_FORWARD_RELEASE_PLAN_20261101.md) supplies collision
decision rules, ordered authority/lifecycle/cash/movement/refund/audit/payout/
Storage/Auth/Edge/client gates, recovery packet artifacts and stop conditions.
No runnable hosted apply manifest is certified without known preimages. No SQL,
local migration, runtime restart, auth/financial mutation, UI/Edge retry, hosted
request, push, main change or deployment ran. Next implementation: forward-only
active-actor live-read hardening plus final-chain negative authorization tests;
separately obtain recovery authorization before any hosted baseline acquisition.
Backend consolidation and Production readiness remain incomplete.

## Task record — 1 November 2026: restore local availability and junction-safe web launcher

Found all three loopback endpoints offline after the session ended. Restored the
preserved dedicated daemon/relay and served the same reviewed artifacts; no stack
recreation, schema/data changes, credentials reread or UI automation retry.
Owned live exec sessions: daemon 1701, consolidated relay 25326, Dashboard 82650,
Mobile 95243. These may end with the session: verify availability before claiming
manual login is currently possible.

Reproduced a launcher defect: Node resolves the module path onto D: through the
workspace junction, but process.argv retained the C: alias; the CLI guard silently
returned success without listening. Canonicalizing argv with realpath fixes only
entry-point detection; port, CSP, file confinement and financial contracts unchanged.
The subprocess junction regression failed before the fix (exit 0 instead of Usage
error), then all three local-web-server Node tests passed. node --check and
git diff --check passed. No Flutter source changed; unchanged CI evidence reused.
Local-only source change follows Mobile dev 11b5f7e1; no push/deployment/new CI.
Browser rendering/authenticated UI acceptance remains blocked by existing tooling;
HTTP health is not E2E acceptance. Next action remains the local manual UI journey,
then independent ledger reconciliation of the actual resulting booking/receipts.

## Task record — 1 November 2026: owner-requested manual local login credentials

Retrieved the existing synthetic accounts from the private local dev runtime; all
three authenticated successfully against http://127.0.0.1:56821. Auth user IDs
matched the saved fixture; active/non-banned profiles confirmed owner=owner,
cashier=cashier, customer=user, with owner/cashier in the synthetic branch.
Created the owner-requested C:/Users/salah/OneDrive/Desktop/LOCAL-TEST-ACCOUNTS.txt
outside Git with test emails/passwords/roles and local app URLs. File ACL is protected
for the current owner and SYSTEM; exact readback verified. No account creation,
password reset, service-role key/token export, hosted access, push or deployment.
No credentials are recorded here. This is fresh authenticated API evidence, not UI
acceptance. Next action: owner signs in manually using that file and the existing
local UI checklist; preserve the isolated target and release/refund gates.

## Task record — 1 November 2026: local UI acceptance and Production compatibility gaps

Scope: local real-app/synthetic acceptance preparation and source/metadata gap report.
No remote push, main edit/merge, Production/Preview deployment, hosted backend
connection/migration/repair, real money, signing change or infrastructure rebuild.
Existing local continuity commit 4fcd4142 was preserved; remote dev refs remain
Mobile 50cc1ce2829704a4fc96c4fb41709e029229f434 and Dashboard
11d0c740341c6aad529e2b9ddb5da86be4f70d8e. Runtime comparison to those revisions passed.

**Local result:** nine core services healthy/isolated, GoTrue health HTTP 200.
Both ignored local configs target the same owned 56821 API/public anon and opt in
to local acceptance. Reused real lib/main.dart artifacts:
Mobile dev-consolidation-mobile-20261031/build/web, Dashboard
dashboard-refund-integration-20261101/build/web. Their worktree runtime trees match
the delivered implementation. Documented Node servers started on 127.0.0.1:51752
and :51751 respectively; HTTP 200 and CSP backend confinement verified.
No fresh build/full tests or API financial journey was repeated. No Production HOLD
artifact was served. The Dashboard build is the explicitly documented temporary
local refund-flag build from the earlier task; base config/release defaults remain OFF.

**UI result:** one node_repl + @oai/sky initialization/list_apps attempt returned
`failed to write kernel assets: The system cannot find the path specified. (os error 3)`.
No discovery/input/screenshot/authentication or alternate UI automation followed.
All essential interactive journeys remain BLOCKED, not PASS. No Android UI tool
was available; native/device tests NOT TESTED. Existing manual checklist was
preserved and updated to the actual now-implemented cash refund dialog.

**Edge:** existing exited v1.77.8 container, internal-only network/http://kong:8000,
12 canonical JS/TS source files matched. Attempted start of that same container
was rejected by automatic policy BEFORE execution (`blocked by policy`, no detail).
No alternative restart/recreate or unauthenticated smoke call was made. Nine core
services and static frontend servers remain available; Edge routes need separate
resolution. Additional Windows CIM enumeration returned no frontend listener
objects; that check is not counted as independent listener verification.

**Source gap findings:** VERIFIED 99 added migration files in Mobile main→dev Git
diff; this does NOT mean 99 absent/applied Production migrations. VERIFIED duplicate
versions 20260927000010 (real_booking_holds/referral_claim_contract) and
20261021120000 (extension_approval_is_not_collection/live_session_read_contract).
No historical renaming or ledger repair. Production effective schema/grants/functions
remain UNKNOWN; the 31 October snapshot match/audit/ledger statements are REPORTED
historical evidence, not new inspection. Dashboard main legacy split discount/
collection versus dev atomic/deposit/refund source is confirmed; legacy cached-client
transition and backend-first compatibility remain gates.

**Artifact:** the held production-configured AAB file still matches 80,985,102 bytes
and SHA256 3F5CB7A488D4B203C11FB640C9B9C9650DAB6687505C58D4C8CE5511EFE10151.
No fresh signature/install/store operation. Its reported source 0d5becf9 differs
from current dev in one runtime file, local_acceptance.dart; that is not proof of
hosted compatibility or acceptance. Existing key material/backup and recovery files
were not changed.

Deliverables:
[local acceptance results/manual actions](audits/LOCAL_UI_ACCEPTANCE_20261101.md),
[Production comparison/dependency order](audits/PRODUCTION_COMPATIBILITY_GAP_20261101.md),
and [sanitized exact source/runtime evidence](audits/evidence/dev-consolidation-20261031/local-ui-readiness-20261101.json).
No new application defect was reproduced through UI; no speculative functional fix.
Reports use VERIFIED/REPORTED/INFERRED/UNKNOWN and keep backup/recovery, authorized
current hosted inspection, effective ledger/schema, UI/device acceptance and
refund enablement as separate gates. This documentation commit remains local only.

## Task record — 1 November 2026: reviewed fail-closed Dashboard Preview delivery

Outcome: reviewed Dashboard source normally pushed and independently verified;
CI and actual deployment metadata are recorded in the closing evidence below.
Connected Preview acceptance remains blocked. Mobile source/remote stays 50cc1ce2;
this current handover continuation remains local until an appropriate Mobile delivery.

**Authorization/evidence:** the owner supplied the full current Vercel command and
direct PROJECT variable-scope verification, then explicitly reauthorized the
previous Preview-only dev delivery if one focused read-only source check passed.
That superseded the previous broad push hold for this exact Dashboard operation only.
main → Production, dev/unassigned → Preview; no settings/variables/domain changed.

**Focused check:** two compile-time String.fromEnvironment constants default empty;
setupInjection rejects missing config BEFORE creating the HTTP client/Supabase client;
main awaits setup before runApp. No alternate dotenv, JS-bootstrap or process-env
configuration injection exists in reviewed app entry/config sources. The provided
build supplies no defines. Expected result is compilation may succeed while startup
fails closed; do not call that a working authenticated Preview or total network
silence (public fonts/CDN resources are separate). No Production fallback exists.
Both repository workflows perform tests/analysis/build/isolated Edge tests, with no
hosted migration or deployment command; vercel.json is only an SPA rewrite.
Readable repository webhook count zero; Vercel acts through its separate Git integration.
No evidence that Vercel waits for GitHub CI was assumed.

**Exact Git operation:** initial local dev d630fdb0, remote dev 6113da82. Commit
`11d0c740341c6aad529e2b9ddb5da86be4f70d8e` changes only AGENTS/evidence; runtime,
assets, tests, dependencies, scripts, workflows and vercel.json are byte-identical
to tested implementation 413826ec. No full local suites/builds were repeated.
Reviewed normal ancestry and clean tree; no active local pre-push hook was found.
One `git push origin refs/heads/dev:refs/heads/dev` succeeded. Independent
`git ls-remote` verified remote dev 11d0c740 AND unchanged remote main
`7573b62b8dce7a556059dba09ab2d964b81562d2`. No force/reset/rebase/PR merge.

**Verification scope:** reuse exact prior 27 focused tests/local real repository
Auth/API/ledger checks and main-build evidence, plus observe new remote CI.
Push runs: Flutter CI [41251334168](https://github.com/salahaldensherief/Playspot_dashboard/actions/runs/41251334168)
and formatting [41251334164](https://github.com/salahaldensherief/Playspot_dashboard/actions/runs/41251334164).
Both completed **SUCCESS**. Flutter job logs: **1375 passed / 3 skipped**;
Windows equipment-visuals **11 passed**; Edge Node **87 passed / 0 failed**;
analysis **no issues**; lib/main.dart release Web build **success, 66.9s**.
Flutter run completed 23:16:44 UTC / 01:16:44 Africa/Cairo, 1 November local.
The opt-in local authenticated suite is not enabled by hosted CI; skips and unit/
widget/Node evidence must not be presented as a connected Preview journey.
No Preview application URL was opened, no sign-in or financial mutation attempted,
and no hosted Supabase Production/Staging endpoint queried.

**Deployment observation:** GitHub deployment/status metadata only, never an
application request. Pre-push latest record labelled Production was
6206651654 / fd463731 (1 September); it does not establish current live alias.
Actual new deployment **7465718043** reports **Preview**, production_environment
**false**, source **11d0c740341c6aad529e2b9ddb5da86be4f70d8e**, state **success**.
Commit Vercel status also reports Deployment has completed.
Preview URL (NOT opened):
`https://playspot-dashboard-jf3in0771-salaheldindev11-6746s-projects.vercel.app`.
Metadata: `https://vercel.com/salaheldindev11-6746s-projects/playspot-dashboard/FuWZDtvpYhoRJKr9budMQVpCGebM`.
This completion was observed while equipment CI still ran, confirming that a
successful Preview deployment is not evidence of CI completion or backend acceptance.
Final CI conclusions and post-delivery Production record comparison are preserved
in [preview delivery evidence](audits/evidence/dev-consolidation-20261031/preview-dev-delivery-20261101.json).
Post-delivery read-only metadata still has latest Production-labelled record
6206651654; no new Production record observed. main remained unchanged. This does
not independently certify the live Production alias, schema or compatibility.
No additional Dashboard push was made to publish a post-deployment report; this
canonical handover update is committed locally in Mobile, with source remote
50cc1ce2 untouched. The exact local continuity commit is discoverable by
`git log -1 --format=%H -- docs/ANTIGRAVITY_FINAL_CODEX_HANDOFF.md`.

## Task record — 1 November 2026: safe dev delivery and Vercel evidence correction

Outcome: Mobile implementation delivered; Dashboard remains completely preserved
locally; project Preview configuration and hosted build command still block its push.
No Vercel setting change or deployment, hosted backend access/migration, main change,
force push/history rewrite or Draft release merge.

**Executed Git delivery:** Mobile real local dev was clean at
`50cc1ce2829704a4fc96c4fb41709e029229f434`; remote dev independently read as
`46cdfafef7b9c50774549c04636297df4ce38380`. Ancestry proved a normal fast-forward.
Reviewed pending delta is local dev tooling/Storage initializer, evidence and handover;
lib, canonical migrations/functions and workflows are unchanged from 46cdfafe.
Both workflow files invoke formatting, analysis, tests, isolated PG17.11/Edge fixtures
and an Android verification build; no hosted deploy/migration/store command.
Read-only repository metadata returned zero webhooks and zero deployment records.
`git push origin refs/heads/dev:refs/heads/dev` succeeded and a separate
`git ls-remote` confirmed 50cc1ce2. This occurred BEFORE the owner's subsequent
instruction to hold any further push/deployment. No more pushes followed.

**CI:** formatting run [41249481875](https://github.com/salahaldensherief/playspot_V2/actions/runs/41249481875)
succeeded. Flutter CI [41249481871](https://github.com/salahaldensherief/playspot_V2/actions/runs/41249481871)
completed **SUCCESS** at 22:55:18 UTC / 00:55:18 Africa/Cairo, 1 November local.
Backend fixtures, analysis, **647 Flutter tests passed / 1 skipped**, and Android
release verification build all succeeded. Job logs explicitly confirm no analyzer
issues and build/app/outputs/flutter-apk/app-release.apk (84.4 MB).
No unchanged local full suites were rerun.
Backend job logs independently contain 87/87 Edge Node tests and the financial
summaries: manual refund 39, payout reconciliation 35, custody 17, partial cash 48.
These are isolated PostgreSQL/handler tests, not hosted schema or live money evidence.
The Android CI verification uses its pre-existing debug-signing opt-in; it is not
the owner-signed release AAB, Play upload or acceptance evidence.

**Vercel evidence:** owner image
`codex-clipboard-48938e03-830a-47d8-a92d-49fb87270bd6.png`, SHA256
`DCBE2A7812ABA3C9C00A55C5F8F3C2489E6FB5A48435802F18D3A86ECCD9277A`,
shows the actual playspot-dashboard project's Environments table. Production
tracks main; Preview tracks all unassigned branches. Settings were not edited.
Owner then reported only TEAM variables scoped Production-only and explicitly
said project Preview scopes/target remain unknown: do not assume safety or push.
Latest known GitHub Preview record is still 7458201304 / 6113da82; actual current
Production deployed SHA/alias is not established by the image or historical record.
Subsequent owner settings inspection confirmed the connected repository above,
Other framework, ./ root, build/web output, Build Override enabled and other command
overrides disabled. Visible build prefix only clones Flutter stable and begins a
Flutter command; the rest remains unknown. This does not prove there are no hosted
migrations or additional deployment commands. Nothing was changed/saved/redeployed.

**Dashboard preservation:** local dev `d630fdb0dfe96cde18a7e269a5ae4b9f39511a17`
includes guidance commits 731e8953/d630fdb0 above implementation 413826ec; remote dev
remains `6113da82da43b8630f042b3be30e3cfeaf2560fd`. Ancestry confirms original
equipment e1363452, refinement 200d995f, launcher d9121a4c and consolidation a54ad29a
remain included. The combo merge's historical overlapping commits were not rewritten;
no duplicate implementation was reintroduced. No Dashboard workflow/vercel.json/
Supabase source changed in the pending delta. Storage/Edge acceptance source belongs
to Mobile; do not copy its local managed-Storage SQL into Dashboard migrations.

**Compatibility:** inspected canonical refund RPC parameter names exactly match
Dashboard's summary/initiation/execution payloads; same required operation/booking/
request/amount/method/shift receipts as the earlier actual local repository journey.
Mobile customer booking badges still handle partial/partially_paid/refunded/mixed;
this is not a Mobile cashier refund-execution screen. Proof path
USER_UUID/BOOKING_UUID/receipt.ext and attach_my_booking_receipt match the private
Storage contract; proof submission remains unpaid until verified collection.
Refund writes remain OFF by default; no new backend/client behavior was changed.
Reuse the exact 27-test/API/ledger/build evidence for runtime 413826ec and prior
11 Storage/7 Edge groups with their documented limitations, not a new E2E claim.

**Remaining:** project-level Preview variables/target and COMPLETE redacted hosted
build command, latest Production deployed source, explicit lifting of the
latest push hold, actual authenticated browser/installed-device acceptance,
independent hosted schema/function compatibility and a verified restorable full
Production backup. Production/Hosted Staging access is still prohibited.
This task's handover update is committed locally only; remote implementation
checkpoint 50cc1ce2 must not be confused with the later local documentation commit.
Sanitized source/push/CI/configuration evidence is
[`dev-delivery-20261101.json`](audits/evidence/dev-consolidation-20261031/dev-delivery-20261101.json).

## Task record — 1 November 2026: local refunds, Vercel gate and permanent continuity

Outcome: safe local implementation/tested API integration; remote delivery and
browser/hosted acceptance remain blocked. No hosted access, push, deployment,
Production-branch edit, main operation or migration application occurred.

Dashboard implements shared booking-details refund UI/Cubit/repository, strict
canonical summary/receipt validation, partial/full lounge-cash requests/returns,
own-shift/permission guards, audited explicit policy override, stable intent IDs and
durable hashed pending journal. Unknown outcomes retain identity and block changed
payloads. Canonical reads recover acknowledged operations after restart. Refund
writes default OFF (`PLAYSPOT_MANUAL_REFUND_WRITES`); unsupported transfer/platform
flows stay disabled. Audit labels distinguish initiated/completed/cancelled stages.
No backend accounting/signature change or dependency upgrade.

Actual source/test commands, sanitized reports and evidence limitations are in
Dashboard `docs/qa/2026-11-01-canonical-refunds.md` and its evidence directory.
Mobile adds `tooling/dev-stack/verify-client-refund.mjs`: independent read-only
ledger checks following the real Dashboard repository run, not RPC success alone.
Both AGENTS.md now permanently require this handover before/after every task.
The historical comprehensive sections below are retained, not silently rewritten.

Final Dashboard commit: **413826ec7239ae46861db016b05a9a0b2cc5ab96**, integrated
locally without conflicts, still NOT pushed. Mobile local source includes 4e4475a0;
this closing handover/verifier commit is its immediate descendant. Identify that
exact commit with `git log -1 --format=%H -- docs/ANTIGRAVITY_FINAL_CODEX_HANDOFF.md`
and recheck actual local/remote refs at the next startup rather than assuming a push.

Final checks: 27 focused tests passed (including 2 translated 360px/1.6-scale
dialog cases); 1 real local Dashboard repository journey passed; independent
read-only SQL confirmed 10000 minor collected/returned, zero net collection and
commission, 2 reversals/requests and 1 payment row, with two initiated and two
completed audit stages. Dart formatting: 1137 files, 0 changed. Full Dashboard
analysis plus final two edited UI files: no issues. Real main release Web build:
passed in 117.5s with ignored explicit loopback public config and local refund flag.
No new remote CI claim; unchanged prior full Flutter/PG evidence was reused.

The original dirty recovery AGENTS/handoff hashes still match
`6145A21EB86322AF5CD58C2B421E8D4B3EBE9391FE2EE305F146572469B27F40` and
`CCE287B9AF93E941D3AA594C50CA61F76A35E7E056F11E996FA7F8D45B00B40D`.
Generated macOS registration changes from local Flutter tools remain unstaged in
the implementation worktree; no unrelated user configuration was replaced.

Attempting to start a NEW local main-build server on 51753 was rejected by automatic
tool policy (`blocked by policy`, no detailed reason). It did not run, no alternate
launch was attempted, and no working new URL or authenticated browser result is
claimed. Compiled build remains in Dashboard implementation `build/web`; normal
manual local acceptance is still needed. Keep this distinct from the successful
real Auth/API/SQL journey. No Production or hosted Staging application/database
endpoints were contacted; GitHub metadata and public documentation reads were allowed.

---

## HISTORICAL RESCUE & DEV HANDOFF SUMMARY - 26 OCTOBER 2026, 21:25+03:00

### 1. Final Git SHAs and Merged PRs

- **Mobile + Backend (`salahaldensherief/playspot_V2`):**
  - `dev` prior to this handoff commit: `b631e54ff75846d6d5d8b014e131a17448bbb2f5` (merged [PR #89](https://github.com/salahaldensherief/playspot_V2/pull/89) at `ac9b9da05673b2139d63847525fb8fefd1971d54` and documentation [PR #90](https://github.com/salahaldensherief/playspot_V2/pull/90) at `b631e54ff75846d6d5d8b014e131a17448bbb2f5`).
  - Post-merge CI on `b631e54ff75846d6d5d8b014e131a17448bbb2f5`: Dart formatting review (`#40350363653`) and Flutter CI (`#40350363654`) both passed (`success`).
- **Dashboard (`salahaldensherief/Playspot_dashboard`):**
  - Final `dev`: `4991e4bb169e81c11fabcefda0c265a1a5370745`.
  - Merged PRs on `dev`:
    - [PR #85](https://github.com/salahaldensherief/Playspot_dashboard/pull/85) (`79fccdfe3b1017680165b639027ef93fa4abf496`): Preview backend isolation and fail-closed Supabase configuration.
    - [PR #86](https://github.com/salahaldensherief/Playspot_dashboard/pull/86) (`91630de429be79a1485b6f7fc447241f6ecd7c20`): Combined atomic cash checkout (#83) and owner staff permission boundary (#84). Post-merge CI (`#40346067725` and `#40346067745`) passed (`success`).
    - [PR #87](https://github.com/salahaldensherief/Playspot_dashboard/pull/87) (`4991e4bb169e81c11fabcefda0c265a1a5370745`): Recovered Codex local development launcher (`scripts/launch_local.ps1`), documentation, and hosted financial contract gap report. Pre-merge CI (`#40371361584` and `#40371361529`) and post-merge `dev` CI (`#40372632548` and `#40372632594`) all passed (`success`).

### 2. Recovered Codex Local Files and Commits

- Located uncommitted Codex work in `C:\Users\salah\Documents\Codex\2026-10-21\files-pasted-by-the-user-playspot\dashboard-local-launch-20261026` on branch `fix/local-development-launch-20261026`:
  - `scripts/launch_local.ps1` (new, 105 lines): PowerShell launcher separating `-Environment Demo` from `-Environment Development`, validating `SUPABASE_URL` and `SUPABASE_ANON_KEY`, rejecting production (`tgpdexoitemmpruepgyt`), rejecting demo ref in `Development` mode, and rejecting privileged `sb_secret_`/`service_role` keys.
  - `docs/LOCAL_DEVELOPMENT_LAUNCH.md` (new, 11 lines): Windows launch instructions and env file contract.
  - `docs/qa/2026-10-26-hosted-financial-contract-gap.md` (new, 18 lines): Hosted vs `dev` SQL contract gap report.
  - `AGENTS.md` (+2 lines) and `README.md` (+2 lines).
  - Unstaged generated `macos/Flutter/GeneratedPluginRegistrant.swift` and git-ignored `.env.demo` were left untouched in the recovery worktree.
- Committed as `0a1e5e253dd16895e32be2fc32bdf5604e2f1cb8` (`chore: add validated local development launcher and hosted contract gap report`) and merged into Dashboard `dev` via [PR #87](https://github.com/salahaldensherief/Playspot_dashboard/pull/87) (`4991e4bb169e81c11fabcefda0c265a1a5370745`).

### 3. Applied vs. Unapplied Migrations

- **Production Supabase (`play spot`, ref `tgpdexoitemmpruepgyt`):**
  - **131 applied migrations** ending at `20261020133056_sync_lounge_review_summary`. Strictly untouched.
- **Separate Demo Supabase (`playspot-demo`, ref `tmqhncduzlavgqoyjcmn`):**
  - **21 applied migrations** ending at `20261017121640_demo_cash_session_start_before_collection`.
- **Unapplied Migrations on Both Hosted Environments (6 files from Mobile PR #89):**
  1. `supabase/migrations/20261025101139_atomic_discount_cash_checkout.sql`
  2. `supabase/migrations/20261025151217_owner_permission_write_boundary.sql`
  3. `supabase/migrations/20261025170000_guard_pre_session_manual_transfer_total.sql`
  4. `supabase/migrations/20261025225255_canonical_booking_collections.sql`
  5. `supabase/migrations/20261025225913_branch_booking_refund_policy.sql`
  6. `supabase/migrations/20261026100000_guard_paid_deposit_payment_quote.sql`
- **Why Hosted DDL Was Not Applied Automatically:** Local machine inspection confirmed that only PostgREST/Auth keys (`SUPABASE_ANON_KEY` and `service_role` JWT in `D:\PlaySpotDemoRuntime\private\`) exist on disk; no direct PostgreSQL connection password, `psql`/`supabase` CLI, or Supabase Management API personal access token (`sbp_...`) is stored locally, and PostgREST (`/rest/v1/`) does not execute raw DDL (`CREATE FUNCTION`/`CREATE TABLE`).

### 4. Actual End-to-End Test Evidence

- **Launcher Validation & Guardrails (`scripts/launch_local.ps1`):**
  - `./scripts/launch_local.ps1 -Environment Demo -ValidateOnly` -> `Validated Demo configuration for project tmqhncduzlavgqoyjcmn.` (exit 0).
  - Production ref (`tgpdexoitemmpruepgyt`) -> rejected (`The production Supabase project is forbidden for local development builds.`).
  - Demo ref (`tmqhncduzlavgqoyjcmn`) under `-Environment Development` -> rejected (`Development mode requires a separate, explicitly prepared development project...`).
  - Secret key (`sb_secret_...`) -> rejected (`A privileged Supabase key cannot be used in Flutter.`).
- **Authenticated Multi-Role E2E Probes Against Live `playspot-demo` (`tmqhncduzlavgqoyjcmn`):**
  - Verified password sign-in (`/auth/v1/token?grant_type=password`), RLS-scoped table reads, and `get_staff_permissions` RPC across all 4 roles for lounge `a1f2c158-6aad-5b9f-88d0-7aecb1def34d`:
    - **Customer** (`demo_c001@playspot-demo.com` / `4a076d31-7ec1-5503-98b9-7c4a77442bb7`): Auth OK; sees 1 lounge, 6 rooms, and only own **3 bookings** under RLS; `get_staff_permissions` returns `role: "user"`, `lounge_id: null`, all 36 staff permissions `false`.
    - **Owner** (`demo_v02_lounge_owner@playspot-demo.com` / `9bfb2467-377f-52d9-9798-392c502fdc76`): Auth OK; sees 1 lounge, 6 rooms, and all **31 lounge bookings**; `get_staff_permissions` returns `role: "owner"`, 34/36 permissions `true`.
    - **Manager** (`demo_v02_manager@playspot-demo.com` / `8d6b4e2d-5c60-5dfc-aba9-1e25d42116f2`): Auth OK; sees 1 lounge, 6 rooms, and all **31 lounge bookings**; `get_staff_permissions` returns `role: "manager"`, 33/36 permissions `true` (`payouts_manage: false`).
    - **Cashier** (`demo_v02_cashier@playspot-demo.com` / `d308b85e-44ca-5ab8-a035-fe93354cca22`): Auth OK; sees 1 lounge, 6 rooms, and all **31 lounge bookings**; `get_staff_permissions` returns `role: "cashier"`, operational cashier permissions `true` (`billing_checkout`, `bookings_create`, `pos_create_orders`, `rooms_view_status`, `sessions_control`, `shifts_open_own`, `shifts_blind_close`) and sensitive owner/manager permissions `false` (`billing_apply_discount`, `billing_void_item`, `bookings_cancel`, `staff_manage`, `shifts_review_and_approve`, `shifts_view_blind_cash`, `payouts_manage`).
  - Confirmed that the unapplied PR #89 RPCs (`checkout_booking_cash_atomic`, `verify_booking_deposit_transfer`, `get_lounge_staff_permissions`, `set_staff_permission`) return `HTTP 404 PGRST202` on `playspot-demo`, so clients fail closed on those new financial/permission write operations until the 6 migrations are applied.
- **Exact-Schema Financial Fixture Evidence (Preserved Locally):**
  - Preserved in `C:\Users\salah\Documents\Codex\2026-10-21\files-pasted-by-the-user-playspot\financial-schema-local\` (`exact_schema_checkout_proof.json`, `exact_schema_movements_proof.json`, `exact_schema_permission_proof.json`, `exact_schema_refund_policy_proof.json`, `exact_schema_transfer_guard_proof.json`).

### 5. Dashboard Launch Command & Canonical Local Setup

- Both canonical checkouts (`D:\flutter_projects\play_spot_dashboard` at `4991e4bb169e81c11fabcefda0c265a1a5370745` and `D:\playspot_V2`) now have git-ignored `.env.demo` and `.env` configured to point to `playspot-demo` (`https://tmqhncduzlavgqoyjcmn.supabase.co`).
- **Validate Configuration Only:**
  ```powershell
  Set-Location D:\flutter_projects\play_spot_dashboard
  ./scripts/launch_local.ps1 -Environment Demo -ValidateOnly
  ```
- **Launch Dashboard in Chrome (Demo Backend):**
  ```powershell
  Set-Location D:\flutter_projects\play_spot_dashboard
  ./scripts/launch_local.ps1 -Environment Demo
  ```
- **Launch Dashboard in Chrome (Dedicated Development Backend, once `.env.development` is prepared):**
  ```powershell
  Set-Location D:\flutter_projects\play_spot_dashboard
  ./scripts/launch_local.ps1 -Environment Development
  ```

### 6. APK and Browser-Preview Status

- **Canonical Dashboard Web Build (`D:\flutter_projects\play_spot_dashboard\build\web\main.dart.js`):**
  - Built cleanly with `flutter build web --release --no-pub --dart-define-from-file=.env.demo` (6,512,607 bytes).
  - Verified embedded project ref: `tmqhncduzlavgqoyjcmn` = `True`, `tgpdexoitemmpruepgyt` = `False`.
- **Live Local Browser Preview (`http://127.0.0.1:51611/`):**
  - Active local server (Node PID `3820`) returns HTTP 200 for `/` (2,774 bytes) and `/main.dart.js` (6,512,445 bytes, `tmqhncduzlavgqoyjcmn` = `True`, `tgpdexoitemmpruepgyt` = `False`).
- **Demo-Connected Android APK (`C:\Users\salah\Documents\Codex\2026-10-21\files-pasted-by-the-user-playspot\outputs\playspot-dev-demo-20261026.apk`):**
  - 200,083,207 bytes, SHA-256 `0251942AEDE65D6D99534F0CBB72CACA30E953C6508A8582E7BA67E6C367CE19`, valid v2 signature, pointing to `tmqhncduzlavgqoyjcmn` (same backend as the Dashboard demo configuration). Physical device installation remains pending a connected `adb` device and hosted migration deployment.

### 7. Remaining Blockers

1. **Hosted Development SQL Migration Deployment:** Applying the 6 PR #89 migrations (plus their prerequisite schema baseline if applied to `playspot-demo`) requires either the Supabase Dashboard SQL Editor or `supabase db push` / `psql` with the database password/PAT after taking a verified database backup.
2. **Manual Refund / Reversal Accounting:** Cancellation and refund-policy snapshots (`booking_refund_policies`) classify refund eligibility, but actual manual refund/reversal money movements (`private.booking_money_movements`) and shift/commission offsets are not yet implemented.
3. **Mixed-Custody Payout Settlement & Platform-Finance Verifier:** `settle_lounge_payout_atomic` still requires migration to movement-derived custody/commission math (`private.booking_money_movements`), and platform-held deposits require a dedicated platform-finance verification path.

### 8. Safe-to-Delete (Deleted) vs. Preserved Branches & PRs

- **Deleted Remote Branches (19 total - all verified 100% ancestor-merged into `origin/dev`, no open PR, and not checked out in any local worktree):**
  - **`playspot_V2` (9 deleted):**
    - `backend/playspot-core-v2` (`87201c8d088458d9b9d18dd090240639a3e6dc85`)
    - `ci/verify-mobile-android-release` (`7866b44bbc2c23dbc65746f74e68832c53bcebe3`)
    - `codex/backend-audit` (`b13fa450899f01d5d73e0669c1ed62e64f5a8583`)
    - `codex/catalogue-tombstones` (`b53a0b6716a93a8881d78dfe67aa48d14e45cc51`)
    - `codex/complete-playspot` (`b55f3ae72f9e95e588c01e68eea1aa23796a5093`)
    - `docs/atlas-open-time-draft-status` (`28d16911b717bc6c33527d56fe535657b12c7eae`)
    - `docs/playbook-system-atlas-20261022` (`24ff85642e5b019d1e3190ea1ee9cc2c0f027f38`)
    - `fix/compact-photo-button` (`4e0f03e155605585411d883157aadc73f6ded58b`)
    - `integration/mobile-financial-permissions-20261026` (`836cb05f366ed503b52b071e5983f1f08b7660e5`)
  - **`Playspot_dashboard` (10 deleted):**
    - `codex/backend-audit` (`a33526aa294287a480556d0f4708a2dd616181f7`)
    - `codex/complete-play` (`c945529fe67d458ea1713e34caaa5723698068f2`)
    - `codex/review-followups` (`cc2f866943eec49282531f91b9d6218a2700a383`)
    - `codex/session-start-cycle` (`69f2a3b37e463b2ca56fde0b657b0e622997791f`)
    - `docs/atlas-open-time-draft-status` (`cb5c7cec884df412f5afc46a28074e6e951460e1`)
    - `docs/playbook-system-atlas-20261022` (`77d8a0b3fbe55fd74a4895fff27853e43e9709e9`)
    - `fix/active-marketing-default` (`0fa929b968960f05501f4163a2402a0e53f98caf`)
    - `fix/scheduler-canonical-close-safety` (`4be53d823f519b8b291412f172bd41a789f66f3f`)
    - `offline_cashier_conflict_resolution` (`37a12c56ff4bf03b2e9b1d388301a081f67a57db`)
    - `supabase_access_check` (`9a1ff9a10290e094f76b7dcdf50d703eabbef121`)
- **Preserved Remote Branches & Open Draft PRs:**
  - All merged branches that are still checked out in local worktrees (`docs/antigravity-final-codex-handoff-20261026`, `docs/splash-final-evidence`, `fix/atomic-discount-cash-checkout`, `fix/branch-refund-policy`, `fix/canonical-financial-movements`, `fix/owner-permission-boundary`, `fix/pre-session-transfer-guard`, `fix/restore-splash-font` in Mobile; `docs/restore-approved-dashboard-ui`, `fix/atomic-dashboard-cash-checkout`, `fix/local-development-launch-20261026`, `fix/owner-staff-permission-ui`, `fix/preview-backend-isolation-20261026`, `integration/financial-dev-20261026` in Dashboard) are preserved so local worktree upstream refs remain intact.
  - All unmerged branches and all open PRs (13 in `playspot_V2`, 5 in `Playspot_dashboard`) are preserved in **Draft** state, including Mobile [PR #63](https://github.com/salahaldensherief/playspot_V2/pull/63) and Dashboard [PR #67](https://github.com/salahaldensherief/Playspot_dashboard/pull/67), which were converted to Draft so no older October 16 audit PR is accidentally merged without review.
  - All 58 local worktrees/clones across `C:` and `D:` and `D:\CodexBackups\Docker\codex-docker-original.vhdx` remain 100% untouched.

### 9. Next NEW Product Development Priorities

1. **Apply the Reviewed Backend Migrations to a Backed-Up Hosted Development Target:** Use Supabase SQL Editor or CLI with DB credentials to bring the development Supabase project up to the `dev` migration head (`20261026100000_guard_paid_deposit_payment_quote.sql`), then run full authenticated cross-client E2E checkout (`checkout_booking_cash_atomic`), deposit verification (`verify_booking_deposit_transfer`), and staff permission toggling (`get_lounge_staff_permissions` / `set_staff_permission`).
2. **Implement Verified Manual Refund & Reversal Ledger Movements:** Add an authorized RPC that writes negative/reversal rows to `private.booking_money_movements` and reconciles `bookings.payment_status`, `booking_payments`, and active shift cash totals when money is actually returned.
3. **Upgrade Payout Settlement (`settle_lounge_payout_atomic`) for Mixed-Custody Movements:** Compute platform-held vs lounge-held net balances and commissions directly from `private.booking_money_movements`, and add a dedicated platform-finance deposit verification workflow.
4. **Integrate Remaining Reviewed Open-Time & Financial Drafts:** Rebase and evaluate Mobile Draft PRs [#75](https://github.com/salahaldensherief/playspot_V2/pull/75) (`feature/open-time-customer-display`), [#82](https://github.com/salahaldensherief/playspot_V2/pull/82) (`test/financial-schema-fingerprint`), and [#83](https://github.com/salahaldensherief/playspot_V2/pull/83) (`fix/open-time-partial-status-contract`) against current `dev`.

---
## LIVE ADDENDUM — 26 OCTOBER 2026, 18:04+03:00 (READ BEFORE OLDER CHECKPOINT TEXT)

**The following is NEWER than the dated original checkpoint below and takes precedence wherever statuses conflict.**

- Owner clarified: PlaySpot remains in **active development/testing**. Consolidate **verified development source** onto `dev`; the owner wants to test the actual integrated apps, not accumulate finished Drafts. This is **not** authorization for uncontrolled loss of hosted data, blind SQL execution, or merging to `main`.
- **Dashboard `dev` is now `91630de429be79a1485b6f7fc447241f6ecd7c20`**. GitHub [PR #86](https://github.com/salahaldensherief/Playspot_dashboard/pull/86), combining cashier PR #83 and employee permissions PR #84, was **MERGED** following successful integrated CI (Flutter CI and Dart format) on `fb1c0763ee04e7b0aac4e8f713fcd58af4cc78c0`. GitHub also marked source PRs #83/#84 **MERGED**. Preview-isolation PR #85 was merged earlier. The post-merge `dev` formatting check passed; post-merge Flutter CI was **in progress** at the time of this addendum: https://github.com/salahaldensherief/Playspot_dashboard/actions/runs/40346067745. Recheck it.
- **Mobile/backend `dev` remains `ac9b9da05673b2139d63847525fb8fefd1971d54`**, integration PR #89 merged. Separate Mobile documentation-only handoff PR #90 is being updated. The remaining Mobile financial/Open Time draft PRs (#75, #82, #83) have **not** been merged and need overlap/compatibility analysis.
- **BOTH source `dev` branches are now integrated for the recent cashier/permissions changes. Hosted SQL has NOT been applied** as a consequence of these GitHub merges. Live Supabase `play spot` (ref `tgpdexoitemmpruepgyt`) has 131 recorded migrations ending at `20261020133056_sync_lounge_review_summary`; separate `playspot-demo` (ref `tmqhncduzlavgqoyjcmn`) has 21 recorded migrations ending at `20261017121640_demo_cash_session_start_before_collection`. New cash/deposit/permission/ledger RPCs are not proven on either hosted environment. The current dashboard `dev` preview fails closed without explicit build-time Supabase config.
- User wants to test using **real hosted development environments**, rather than test only mocks. Treat hosted data and Auth users as worth preserving even if the product is prelaunch: first classify which accounts, bookings and payments are genuine vs disposable, capture a restorable backup/recovery path and migration compatibility check, then run scoped authenticated development tests. **Never mistake a merged SQL file for a deployed migration.** Do not operate on `main` or deploy user-facing production without separate approval.
- **Branch hygiene:** GitHub currently lists **81 Mobile remote branches** and **75 Dashboard remote branches**, including `dev` and `main`; count is not proof of obsolescence. Preserve branches for open Draft PRs, unmerged unique changes, release recovery, and the many dirty local Codex worktrees. Deletion candidates must be individually proven fully contained in `dev` or otherwise intentionally superseded, and **must not** be checked out in a dirty local worktree. Prefer deleting only reviewed merged, no-longer-used feature refs; never mass-delete by date or prefix. Retain handoff records and any recovery refs until Antigravity successfully imports them.
- **Current next step:** verify post-merge Dashboard CI; establish backed-up hosted development DB contract; apply only reviewed migrations to the explicitly selected development backend with rollback plan; test authenticated customer/owner/cashier, fixed/Open Time, deposit + cash, staff permissions, cancellation/refund eligibility and ledger/payout integrity; then deliver a truly usable same-backend APK + Dashboard preview. Previous demo APK is NOT financial E2E acceptance.

### Updated first message for Antigravity

> Read both repository `AGENTS.md` and `docs/PLAYSPOT_SYSTEM_ATLAS.md`, then this LIVE ADDENDUM and all prior Codex handoff evidence. Mobile/backend `dev` is `ac9b9da05673b2139d63847525fb8fefd1971d54`; Dashboard `dev` is `91630de429be79a1485b6f7fc447241f6ecd7c20`, with cashier + permissions PR #86 and predecessor PRs #83/#84 merged as **source-only dev integration**. Recheck branches/CI; preserve every dirty worktree on C: and D:. Audit all 81/75 remote branches for safe cleanup but never delete any unmerged or dirty-worktree branch. The owner is in prelaunch dev and wants real hosted development testing; choose and verify a backed-up, recoverable hosted backend and distinguish development test records from important data before applying any SQL. Set explicit Supabase staging/development build-time URLs and keys; ensure no hidden production fallback. Verify Auth, RLS, finance, refunds and payouts under real users; deliver a same-backend installed APK and Dashboard preview. Never claim source merges deployed SQL, never blindly mutate live finance rows, never touch main, never force/reset/clean or remove Docker backups. Report verified test evidence and any blockers.

---

## Read this first

This is a dated checkpoint, not proof that any source migration is deployed. Read `AGENTS.md` and `docs/PLAYSPOT_SYSTEM_ATLAS.md` in both repositories, then fetch both `origin/dev` branches and inspect worktrees/dirty changes before editing. Never reset, clean, force-push, overwrite a dirty worktree, deploy to production, apply SQL to the production project, or touch the Docker VHDX backup at `D:\CodexBackups\Docker\codex-docker-original.vhdx`.

Canonical repositories: `salahaldensherief/playspot_V2` (Mobile + SQL), local checkout `D:\playspot_V2`; `salahaldensherief/Playspot_dashboard` (Flutter Web), available checkout `C:\Users\salah\Documents\Codex\2026-10-21\files-pasted-by-the-user-playspot\dashboard-atomic-checkout`. Both target **dev**, never main. The owner authorized verified dev integration, not production deployment.

## Verified Git state and work in this turn

| Repository | Remote `dev` | Merged | Still Draft/local |
| --- | --- | --- | --- |
| Mobile + backend | `ac9b9da05673b2139d63847525fb8fefd1971d54` | [PR #89](https://github.com/salahaldensherief/playspot_V2/pull/89), combining #84–#88 as source-only dev work | [#75](https://github.com/salahaldensherief/playspot_V2/pull/75), [#82](https://github.com/salahaldensherief/playspot_V2/pull/82), [#83](https://github.com/salahaldensherief/playspot_V2/pull/83) remain separate. Local integration branch `integration/financial-dev-20261026` at `d30b18cea32acebea2cf8cec43f74e4d3abaad6e` predates the externally completed #89 merge and is redundant; preserve it until reviewed. |
| Dashboard | `79fccdfe3b1017680165b639027ef93fa4abf496` | [PR #85](https://github.com/salahaldensherief/Playspot_dashboard/pull/85) merged a Preview isolation fix from `b7b54ce43afafaaa49a172d863776d1a4b555f81` | Cashier [#83](https://github.com/salahaldensherief/Playspot_dashboard/pull/83) and owner-permission [#84](https://github.com/salahaldensherief/Playspot_dashboard/pull/84) remain Draft. Combined [Draft PR #86](https://github.com/salahaldensherief/Playspot_dashboard/pull/86) at `fb1c0763ee04e7b0aac4e8f713fcd58af4cc78c0` contains both against current dev; both CI workflows passed. |

PR #85 was necessary because Vercel builds `dev` pushes as Preview and the Dashboard's old `lib/core/constants/app_constants.dart` had production Supabase URL and anon key fallbacks. PR #85 removes the fallbacks so builds without explicit Dart defines fail closed. The Vercel project has production-targeted Supabase variables; no preview-targeted variables were listed. `dev` deployments are Preview (`target: null`); last inspected production deployment came from `main` commit `fd46373158f41cef21b7e380045868c3b8afae59`. Old already-published previews may still have embedded production fallback and should not be shared as staging.

Only a **Preview isolation** change was merged in Dashboard this turn. The combined financial and permissions Dashboard code was exercised locally and preserved in Draft PR #86, but not merged because the separate hosted demo backend lacks its new RPCs and authenticated integration was not proven. PRs #83/#84/#86 should be advanced only after backend-first isolated staging validation and a safe preview build configuration. Source merge #89 did **not** apply SQL to any hosted project. This checkpoint is also preserved in Mobile [Draft PR #90](https://github.com/salahaldensherief/playspot_V2/pull/90), documentation only.

## Exact verification, with limits

- Mobile/backend PR #89 integration commit `836cb05f366ed503b52b071e5983f1f08b7660e5`: [Flutter CI #40309123430](https://github.com/salahaldensherief/playspot_V2/actions/runs/40309123430) and [formatting #40309123204](https://github.com/salahaldensherief/playspot_V2/actions/runs/40309123204) both reported success. PR #89 merged as `ac9b9da...`. These CI fixtures use PostgreSQL but are not full hosted Auth/browser tests.
- Dashboard combined local integration at `16c9e22...`: `flutter analyze --no-fatal-infos` found **0 issues**; full `flutter test --reporter compact` finished **1,337 passed, 2 skipped**; `dart format --output=none --set-exit-if-changed lib test` checked **1,121 files, 0 changed**; `flutter build web --release --no-pub` succeeded. Unconfigured `build/web` contained neither production nor demo Supabase project ref. The financial tests are mocked client contracts, not signed-in backend flows.
- Dashboard Preview safety PR #85 at `b7b54ce...`: [Flutter CI #40339176500](https://github.com/salahaldensherief/Playspot_dashboard/actions/runs/40339176500) and [formatting #40339176482](https://github.com/salahaldensherief/Playspot_dashboard/actions/runs/40339176482) succeeded before the dev merge. Recheck CI on merged dev `79fccdfe...` before claiming post-merge CI.
- Combined Dashboard Draft PR #86 at `fb1c076...`: [Flutter CI #40341604002](https://github.com/salahaldensherief/Playspot_dashboard/actions/runs/40341604002) and [formatting #40341604007](https://github.com/salahaldensherief/Playspot_dashboard/actions/runs/40341604007) both succeeded on the merged-against-current-dev head. These CI checks still do not exercise real hosted Auth or canonical SQL.
- Vercel built Draft PR #86 as a READY Preview at `https://playspot-dashboard-gj1t6ef5c-salaheldindev11-6746s-projects.vercel.app/` with `target: null`; its fetched `main.dart.js` contained neither production nor demo Supabase project reference. This Preview is deliberately unconfigured and cannot serve as the requested authenticated demo.
- Vercel built Dashboard `dev` `79fccdfe...` as a READY Preview at `https://playspot-dashboard-2a3ptvqf0-salaheldindev11-6746s-projects.vercel.app/`, not a production deployment. HTTP `/` returned 200; the fetched deployed `main.dart.js` contained neither production nor demo Supabase project reference. It is intentionally **not a usable signed-in staging preview** because no isolated backend is configured for that Preview. The latest inspected production deployment remains on `main`.
- A separate local Dashboard build from combined Draft PR #86 commit `fb1c076...` used explicit demo-project Dart defines. Its compiled `main.dart.js` contains the demo ref and no production ref. A local static server on `http://127.0.0.1:51611/` (Node PID 3820 at this checkpoint) returned HTTP 200 for `/` and `/main.dart.js`. The in-app browser actually rendered the English `/login` page with email/password fields and Sign In button. The tab was left open. This is **limited visual access**, not authenticated acceptance: no credentials were supplied, and the demo backend lacks canonical finance/permission RPCs. Server source: `...\outputs\serve_dashboard_preview.cjs`; build root: `...\integration-dashboard-20261026\build\web`. Restart the local server if the process ends.
- Earlier exact-schema financial evidence belongs to the previous Docker engine: the schema-only snapshot had 3,607/3,607 application catalog fingerprints, and isolated rollback fixtures covered deposits, mixed cash, checkout concurrency, permission denial and policy snapshots. This turn **could not re-run** those fixtures: after a Docker Desktop restart the active engine has no containers/images and localhost port 55443 is unavailable. The 1.3 MB schema-only dump and evidence files remain at `C:\Users\salah\Documents\Codex\2026-10-21\files-pasted-by-the-user-playspot\financial-schema-local`. Do not equate the fingerprint with a full managed Auth clone. Preserve the old Docker VHDX and inspect Docker contexts/storage before any reconstruction.
- Separate hosted project `tmqhncduzlavgqoyjcmn` is named `playspot-demo`. Read-only inspection found 73 public tables, 269 Auth users, 24 lounges, 144 rooms and 655 bookings. Its migration list stops at `20261017121640_demo_cash_session_start_before_collection`; `checkout_booking_cash_atomic` and `private.booking_money_movements` were absent. No SQL was applied there. Do not assume the accounts/data are disposable without reviewing ownership, backup and rollback.
- The local Dashboard login page was checked in a real browser, but **no signed-in current-Dashboard owner/cashier test** or Android device install was completed. After finding local demo test accounts on D:, direct password Auth and `/auth/v1/user` calls succeeded for both the demo owner and customer, and both returned the expected local user IDs. Credentials and tokens were never printed. This proves those two demo Auth accounts work, not that the current Dashboard or financial RPCs work. A successful compile and APK signature check do not prove authenticated flows or installability on a device.

## Demo-connected Android artifact

Built from Mobile/backend `dev` commit `ac9b9da...` with explicit build-time URL and public publishable key for the **separate demo project**, not production. Local artifact: [playspot-dev-demo-20261026.apk](C:/Users/salah/Documents/Codex/2026-10-21/files-pasted-by-the-user-playspot/outputs/playspot-dev-demo-20261026.apk). SHA-256: `0251942AEDE65D6D99534F0CBB72CACA30E953C6508A8582E7BA67E6C367CE19`, 200,083,207 bytes. `apksigner verify` reported a valid v2 signature and one signer; package `com.playspot.client`, min SDK 24, target SDK 36. The debug kernel contains the demo project reference and no production project reference. `adb devices -l` found no connected device, so physical installation and sign-in were untested. **Do not use this APK for financial acceptance:** the demo project lacks the new backend migration contract. No demo credentials are documented or shared here.

## Financial and operational invariants / release blockers

No payment gateway exists. Manual InstaPay/wallet proof is not receipt of money. Owners configure a small reservation deposit; no-deposit cash booking remains allowed where authorized. A verified deposit is only partial collection. Final bills can include time, extension and canteen. Movement-level method/custody/shift/commission/idempotency must reconcile with booking, payment and payout aggregates. An earlier synthetic example was EGP 20 verified lounge-held transfer + EGP 130 cash on EGP 150 gross. Platform-held transfer needs a separate authorized platform-finance verifier. Cancellation/refund-policy eligibility does not mean money was returned. Actual verified manual refund/reversal accounting and mixed-custody payout settlement are unfinished. Existing legacy clients and tabs can fail closed after partial collection. Older payouts and history need migration and reconciliation rules, not inferred collection methods.

Open Time/fixed-session final collection, canteen charges and state transitions still need signed-in end-to-end checks. Owner/employee permissions require RLS and revocation checks under real Auth. Offline cashier writer fencing, native operations and Windows Bridge/hardware are not production-verified. Preserve approved Dashboard UI; rejected Live Operations redesign is not a target.

Read-only D: discovery after this checkpoint: `D:\PlaySpotWork\mobile` and `D:\PlaySpotWork\dashboard` are older handoff checkouts with extensive dirty changes; `D:\PlaySpotDemoRuntime\private` contains local demo owner/customer test account material and a public demo client configuration; never copy credentials into Git or reports. That runtime has an older read-only demo client, not the current combined financial branch. `D:\PlaySpotQA\reports` contains older October 15 QA evidence. `D:\CodexBackups\Docker\codex-docker-original.vhdx` is a 15,799,943,168-byte backup and must remain untouched. The active Docker Desktop context had no containers and its WSL distro was stopped on inspection; this D: inventory does not restore or revalidate the previous exact-schema container.

## Current worktrees and preservation warnings

Important Mobile paths: `D:\playspot_V2` is local `dev` at `ac9b9da...` and clean; `...\mobile-staging-build-20261026` is `build/staging-apk-20261026` at `ac9b9da...` with seven Flutter-generated desktop files modified by `flutter build`; `...\integration-mobile-20261026` is at `d30b18c...` with seven generated files modified; `...\handoff-mobile-20261026` is the docs branch for Draft PR #90 (verify its latest remote head before editing). Important Dashboard paths: `...\dashboard-atomic-checkout` at `641725a...` clean; `...\dashboard-owner-permissions` at `b324e41...` has one pre-existing dirty `AGENTS.md`; `...\dashboard-preview-safety-20261026` at `b7b54ce...` clean; `...\integration-dashboard-20261026` at `fb1c0763ee04e7b0aac4e8f713fcd58af4cc78c0` is clean. The generated macOS change from this integration worktree is preserved in Git stash `793f6ce235a5231995fd91349111c67816b2c6ed`; an apply after merging dev reported already up to date, so do not drop it without inspection. Additional unrelated dirty worktrees observed: `C:\Users\salah\.codex\worktrees\playspot-full-audit\playspot_V2` (8 files), `...\work\dashboard-current` (1), `...\playspot-ops-dashboard` (5), `...\scheduler-safety-eval` (1), and `...\playspot-splash-font` (7 generated files). **Enumerate exact files before touching any of them.** No cleanup was performed.

## Next 10 safe tasks, dependency order

1. Fetch both current `dev` heads; re-read both `AGENTS.md` and Atlas files; confirm all above worktrees, PR heads, dirty files and merged CI without resetting anything.
2. Verify Dashboard merged `dev` CI and Vercel Preview `79fccdfe...` completion; confirm compiled Preview cannot contact production and old previews are not shared as staging.
3. Establish a staging backend with an actual restorable backup and full Auth/PostgREST/Storage. Either restore the exact schema into a **new** isolated Docker context without touching the old VHDX, or prepare the separate hosted demo after documenting backup/recovery and migration compatibility.
4. Apply the six Mobile #89 SQL migrations **only** to isolated staging in timestamp order; compare effective signatures, grants/RLS, triggers, constraints and baseline data first. Do not replay old migrations or touch production.
5. Run exact-schema rollback and real authenticated role tests for checkout, deposits, permissions, shift ownership, duplicate/lost ACK, refund eligibility, canteen and full/partial settlement. Reconcile movements, payments, shift_payments and ledgers, not merely RPC success.
6. The local combined Dashboard branch already includes current `dev` at `79fccdfe...`; fetch any newer `dev` before further edits. Compare #83/#84 RPC payloads and receipts to the staged backend and deployed legacy-client behavior while preserving its generated-file stash.
7. Build a Dashboard Preview with explicit **staging** Dart defines and inspect the actual compiled project reference. Verify owner/cashier login and Arabic/English flows in a real browser; then merge #83/#84 to `dev` only if the integrated flow is safe.
8. Implement authorized manual refund/reversal movements with verified actual return, partial/full/duplicate/concurrent tests, commission and custody adjustments; keep this as a focused Draft until exact-schema acceptance.
9. Fix mixed-method/mixed-custody payout settlement from method-specific movements, including negative offsets and reconciliation; add protected platform-finance deposit verification. Never mark a screenshot or cancellation as paid/refunded.
10. Build one shared staging-connected Dashboard/Android pair with synthetic owner/cashier/customer accounts; test device installation, real Auth, booking through final settlement, permissions, reports and failure recovery. Only then provide credentials and a Preview URL. Production approval remains a separate step.

## Specific successor entry points

- Mobile SQL: `supabase/migrations/20261025101139_atomic_discount_cash_checkout.sql`, `20261025151217_owner_permission_write_boundary.sql`, `20261025170000_guard_pre_session_manual_transfer_total.sql`, `20261025225255_canonical_booking_collections.sql`, `20261025225913_branch_booking_refund_policy.sql`, `20261026100000_guard_paid_deposit_payment_quote.sql`.
- Baseline payout: `supabase/migrations/20261011065428_payout_cash_commission_settlement.sql` and `20261011133001_latest_commit_contract_hardening.sql`; use the latest effective definition, not simply the earlier file. Financial fixture sources: `supabase/tests/financial_contract/*.cjs`.
- Dashboard: `lib/features/bookings/data/datasources/booking_remote_data_source_impl.dart` (`checkout_booking_cash_atomic`, `verify_booking_deposit_transfer`), `lib/features/permissions/data/data_sources/permissions_remote_data_source_impl.dart`, `lib/core/constants/app_constants.dart`, and `test/features/bookings/*contract_test.dart`, `test/features/permissions/staff_permission_contract_test.dart`.
- Evidence: `docs/audits/PLAYSPOT_CANONICAL_BOOKING_MOVEMENTS_20261026.md`, `PLAYSPOT_BRANCH_REFUND_POLICY_20261026.md` in Mobile; `docs/qa/2026-10-25-atomic-cash-checkout-integration.md`, `2026-10-25-owner-staff-permissions.md`, `2026-10-26-dev-preview-safety.md` in Dashboard.

## Minimal local recovery

1. Inspect the configured Docker context and `docker ps -a` **before** using any Docker storage. The active restarted engine currently has no containers/images; do not delete/reset its VHDX or the backed-up VHDX.
2. `git fetch origin dev` in each repository; compare `origin/dev` with the SHAs above. Use `git status --short --branch` on each named worktree. Preserve the ignored APK and `financial-schema-local` evidence.
3. For a safe client test, the source-only Dashboard combined branch is at `...\integration-dashboard-20261026`; backend SQL source is in Mobile `origin/dev`, but no matching hosted database exists yet. Do not point combined clients to the production Supabase project.
4. The APK above points only to the separate demo backend and is for limited non-financial exploration until staging is upgraded and sign-in/device testing passes.

## Ready-to-paste Google Antigravity continuation prompt

Continue PlaySpot from `ANTIGRAVITY_FINAL_CODEX_HANDOFF.md` dated 26 October 2026. Discover both repositories and every dirty worktree first; preserve all local branches, generated files, ignored artifacts, database dumps and Docker VHDX backups. Mobile/backend `dev` is `ac9b9da05673b2139d63847525fb8fefd1971d54` after merged PR #89. Dashboard `dev` is `79fccdfe3b1017680165b639027ef93fa4abf496` after merged Preview isolation PR #85; Dashboard financial PRs #83/#84 remain Draft. Production Supabase is `tgpdexoitemmpruepgyt` and must never be modified without separate explicit approval. The distinct `playspot-demo` project `tmqhncduzlavgqoyjcmn` has old migrations and lacks the canonical checkout/movement contract. First establish backup/recoverable full-Auth staging, apply only reviewed missing migrations there, run real signed-in owner/cashier/customer cross-client tests and movement/shift/ledger invariants, then integrate Dashboard Draft work into `dev` if safe. Continue refund, payout and platform-finance work as separate exact-schema-tested Draft changes. Do not deploy production, merge to main, reset/clean/force-push, or claim an unauthenticated preview or compiled APK proves end-to-end readiness. Report exact commits, CI, tests, preview/APK status and blockers in Egyptian Arabic.

## Final recorded verification

Full Dashboard suite at649a53ec completed1448PASS/6SKIP/4FAIL143s. Four failures
were equipment AR/EN390/1440 golden differences. All four actual images were inspected,
and every rendered test image SHA256 matched DeepSeek's delivered updated reference.
Adopted those reviewed references in ee33485a. Focused equipment suite11/11PASS7s.
No blanket golden regeneration, no claim of a second full-suite execution.

Final exact runtime source649a53ec Web build PASS156.9s. Artifact
D:/PlaySpotReleaseDelivery/20261111/dashboard-649a53ec/build/web,
JS SHA256E6A4103CB0A357899C04F33DA8EFD0D45ADAA347B633C41F1E65BFF0BD2ECD2D.
Switched ONLY the owned static server process to this artifact. Actual reload of
127.0.0.1:51861/lounge-admin/live-operations confirms Active Sessions2 and occupied2
with6 total rooms,3available/1maintenance. Final imageowner-live-final-649a53ec.png.
Existing open-time display defect persists and remains a P1 contract gate.
Fresh get_lounge_bookings_page response fields were recorded without credentials
in booking-response-shape.json; its data omits Open Time fields. Source model
requires is_open_time/open_time_started_at. No financial display inference added.

The integrated Mobile source is WIDGET TEST VERIFIED and analyzer verified only.
The Dashboard cases listed above are BROWSER VERIFIED in authenticated DarkEN.
AR/EN Light/Dark operational matrix, cashier operations and Android remain NOT YET
ACCEPTED. Auth5profiles and lab isolation are independently verified, financial
scenario claims are pending review/rerun. Core release remains HOLD.

---

## DESIGN HANDOFF ADDENDUM — 30 NOVEMBER 2026 (ISOLATED LOUNGE CARD COMPOSITION REVIEW)

**Status:** `PROTOTYPED` + `VISUALLY VERIFIED` in an isolated Flutter preview.  It is
`AWAITING OWNER APPROVAL`; it is **not implemented in the integrated Mobile app**.
Production and the release remain HOLD.

### Scope and owner-protected decisions

- The scope was one evidence-based Lounge Card composition proposal, not a whole-app
  redesign.  The owner-protected three-tab floating glass Bottom Navigation with its cyan
  active state is preserved and was not edited.
- The original Lounge Card remains a refinement target: full-cover lounge media, cyan frame,
  glass treatment, gaming character, discovery grid, heart and operating-status badge all
  remain recognizable.  No Concept A/B or HTML mockup was put forward as an implementation.
- The accepted visual-research package remains frozen at
  `D:\PlaySpotDesign\design-research-review-20261116` (56 tracked research files verified
  unchanged).  The composition contract deliberately used the already accepted Airbnb,
  Playtomic, Xbox, Wego, Fever and KiberPride findings; no new broad research cycle was run.

### Isolated deliverable and exact sources

Workspace: `D:\PlaySpotDesign\composition-20261116`

- Contract: `COMPOSITION_CONTRACT.md` defines hierarchy before style values: image/name are
  primary; rating average plus review count and start price plus unit are comparison-level;
  location, distance and equipment are supporting; the open/closed badge is only an
  operational state, never room availability or a booking promise.
- Isolated proposal widget:
  `preview\lib\art_core\widgets\cards\composition_lounge_card.dart`.
- Isolated fixture preview:
  `preview\lib\composition_preview.dart`; nullable rating-state model:
  `preview\lib\composition_rating.dart`; focused test suite:
  `preview\test\composition_test.dart`.
- The baseline Original and earlier V2 sources are copied into the preview only for comparison.
  They were not changed.  The protected original bottom-nav source fingerprint and the three
  pre-existing card source fingerprints were also checked by the delivery verifier.

### What the single proposal changes, and why

1. **Title:** reserves two readable lines instead of the original one-line clip.  This fixes
   long Arabic/English lounge names and keeps the two-column metadata aligned.  Trade-off:
   short names leave a small deliberate quiet area; card height remains the V2 234px height.
2. **Rating:** remains visible in every state and occupies its own comparison line.  Verified
   zero is shown as `0.0 (0 تقييم)` / `0.0 (0 ratings)` with a neutral star; positive fixture
   data carries average and count; unavailable data is explicitly `التقييم غير متاح` / `Rating
   unavailable`, never converted to zero.  The visible fallback fixes V2's ambiguous state
   without inventing a review value.
3. **Price:** the start value, EGP and time unit are grouped in one readable line rather than
   using a large button-like price pill.  This retains the cyan PlaySpot price accent while
   recovering information space and avoiding a false action affordance.
4. **Reading region:** the existing local glass layer has a stable dark content backing.  It
   keeps text readable over bright, dark, busy and poor-quality media in both themes.  The
   trade-off is that the lower media zone is more subdued; the full-cover image and cyan/glass
   identity remain visible.

All records are explicitly labelled synthetic in the preview.  Four distinct local fixture
images exercise bright, dark, busy and lower-quality media; names, ratings, price shapes,
locale, theme and operational state vary.  These fixtures are visual test data, not customer
ratings, live availability or product assets.

### Verified evidence

- Flutter web build: successful (`buildHash`
  `b0df362f2f4573dc5939d334f94448f5ff76d8d1cdec414acfee3b2d5e12f678`).
- Focused widget suite: **9/9 passed**.  It covers zero, positive and unavailable rating
  states plus Arabic/English at 360px and 390px in Light/Dark, asserts card text constraints,
  and reports no rendered exception.  Log:
  `D:\PlaySpotDesign\composition-20261116\evidence\delivery-tests.log`.
- Chrome/Playwright capture: **24 real Flutter-web captures**: Original/V2/proposal ×
  Arabic/English × Light/Dark × 360/390.  Capture manifest:
  `evidence\final-render-matrix.json`; capture log:
  `evidence\delivery-capture.log`.
- Reviewable rendered evidence:
  `screenshots\comparison-ar-dark-390.png`, `screenshots\proposal-theme-matrix.png`,
  `screenshots\proposal-rating-states.png`, and `REVIEW.html`.
- `node verify-delivery.mjs` on 30 November confirmed 24 captures, four distinct fixture
  hashes, all 9 tests, unchanged 56 research files, and protected repository baselines.
  Integration Mobile was clean at `23754ed65d9bd2e51aed66765cc1150acb1bab82`.
  Integration Dashboard remained baseline-matched at
  `5b38868700ad9f10fba4ccd71794c2cc0218d342`; its pre-existing dirty set is
  `macos/Flutter/GeneratedPluginRegistrant.swift` plus
  `test/features/bookings/failures/` (17 paths), untouched by this work.

### Data-contract boundary for a future approved implementation

The design preview uses a separate nullable `RatingEvidence` fixture because the present
mobile decoder can collapse a missing `rating` into `0`.  A future approved production change
must trace the actual lounge RPC/DTO fields for both average and review count and preserve the
three states (verified zero, positive, unavailable).  It must not infer missing data as zero,
invent values, or modify booking, financial, permissions, pricing or availability contracts.

### Required next decision

The owner must approve/revise this **one** Lounge Card composition before any Home Header,
Search, Activity Discovery, Profile, Room Details, Dashboard redesign, or integrated Flutter
UI changes begin.  No integration commit, push, deployment, hosted-database access, backend
contract change or production change was made by this design work.
