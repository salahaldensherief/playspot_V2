# Optional Bridge integration specification — 9 November 2026

DESIGN ONLY. No experimental Bridge code is integrated into core. Owner approval,
security/contract tests and interactive acceptance are required before implementation.
Source reviewed: core Dashboardfc23eb53 (help addition6ff8dd2a does not change
session authority), independent Bridge4ac929e plus local onboarding correction.

## Actual insertion points

- `features/bookings/presentation/widgets/station_control_drawer.dart`:
  `StationControlDrawer.show` forwards the existing Login, Permissions, Booking,
  Dashboard, Room, Shift and ClientRequests Cubits. Its BookingCubit builder finds
  the current booking and handles a removed booking. Add an optional device panel
  BELOW the existing session summary, beside no financial action; do not replace
  `SessionControlActions`, its shift context or `SessionClockHost`.
- `session_control_actions_state.dart`: `_end` uses canonical Open Time close or
  DashboardCubit.endSession; `_collect` uses canonical receipt checkout. Neither
  operation may await, issue or depend on a Bridge command. Preserve these paths.
- `room_occupancy_card.dart`: optional device connectivity indicator only. It must
  never set room availability, occupancy, session time, payment status or price.
- Device Management is a separate, permission-gated route for enrollment,
  assignment and revocation. Daily warnings belong in Live Operations → Manage
  Session. Do not copy the standalone navigation, synthetic sessions or operators.

## Required authority boundary and request contract

Core Supabase remains identity, active account, membership, branch, booking,
session, pricing, money and permission authority. Bridge's local owner login and
POST operator/sessions endpoint are synthetic-test facilities, not production
authority or SSO. Browser must never be allowed to self-attest a real session.

A reviewed core-server adapter must authorize the ACTUAL authenticated actor for
the selected branch/room/current booking and issue a short-lived signed capability
for one supported action. This adapter does NOT exist yet. Its reviewed contract
must bind issuer/audience, actor, lounge, room, canonical booking/session identity,
server-controlled monotonic session revision, allowed warning action, expiry,
assignment revision and unique intent/idempotency ID. Core does not currently
provide a verified Bridge revision/signature contract: do not fabricate one from
a client clock, cached booking, user metadata or an assumed column.

Bridge verifies signature/key rotation/audience/expiry, mapped room ownership,
assignment revision and current session intent before queueing. The agent verifies
the same device/session/assignment fencing before executing. Closure/revocation
must make old capabilities and queued commands fail closed, including disconnected
agents. Define maximum queue lifetime and reconnect semantics in contract tests.
Retries reuse the same captured operation ID and payload; changed context requires
fresh authorization and explicit action. An uncertain response is never success.

Current wire command `show_session_warning` uses room_id, session_id,
session_revision and idempotency_key. Receipt states queued/delivered/ACK/executed
remain distinct. Device-reported execution is not physical verification. Missing
capability or permission disables the control, with a clear explanation. No lock,
unlock, shell, shutdown, USB or automatic post-payment/post-close device command.

## Core client structure and failure isolation

Use the current presentation/domain/data pattern: narrow Bridge repository and
typed response mapping in data, drawer-scoped status/command Cubit, native shared
Dashboard controls and localization. Cancel subscriptions and discard late results
on actor, selected branch, room, booking/session revision or device assignment
change. Do not attach the device stream to BookingCubit or a global second clock.

An explicit OFF-by-default feature flag plus environment/branch capability gate
is required (not implemented by this document). Disabled means no Bridge network
request. Enabled uses bounded request timeouts and independent error/retry state;
Bridge offline must leave booking, session end, collection, shifts and receipts
usable. No fallback synthetic sessions, devices or false online state.

Permitted views: room/device, online/offline/stale, heartbeat timestamp,
capabilities, scoped command history and errors. Existing core `sessions_control`
alone is not proof of server authorization for a device command; the adapter must
enforce the approved granular policy and active branch on every request.

## Security and delivery gates

1. Approve the integration scope separately. Keep standalone Git metadata and
   recovery assets independent. No copy of its .git, local identities or secrets.
2. Independently validate real core session/revision/permission contracts and room
   mapping. Synthetic `lounge_a/room_a` is not a canonical core room identifier.
3. Add signed server context, expiry/revocation/rotation/replay tests and negative
   owner/cashier/cross-branch cases. No user_metadata authorization.
4. Validate supported browser→local transport. Current HTTP8797 is loopback TEST
   ONLY; it proves no secure deployment transport. HTTPS trust/private-network
   access/browser mixed-content requirements remain unresolved. No global trust
   changes or security interstitial bypass is authorized.
5. Retest SQLite single-writer/restart/competing process/crash behavior; define
   disk-full/power-loss recovery. One file lock is not distributed coordination.
6. Actual AR/EN browser and separate simulated-agent acceptance, stale/revoked
   intent, lost ACK and reconnect. Test core financial flows while Bridge fails.
7. Backend-first compatible rollout/recovery, independently restorable backup,
   hosted schema/function compatibility and explicit release authorization remain
   required. Core first release must not wait for experimental Bridge completion.
