# P1 session timer and booking-page response correction — 11 November 2026

## Root cause and flow

Authenticated Live Operations uses BookingCubit -> BookingRepository ->
BookingRemoteDataSourceImpl.getBookings -> public.get_lounge_bookings_page ->
PaginatedResult mapper -> BookingModel -> RoomSessionTimer. The live feed uses
LiveSessionTimerBox and Manage Session uses SessionLiveClock.

Local PostgreSQL has is_open_time=true and a real open_time_started_at timestamp
for Lab PC Arena2. The paginated RPC omitted the flag, timestamps, snapshot and
absolute schedule instants. Model consequently defaulted isOpenTime=false and
used the legacy scheduled end. It rendered Open Time as expired fixed time and
showed the unfinished total0 as a booking total. Fixed sessions had a separate
widget defect explicitly prefixing a minus sign to overtime. Old Lab seed dates
were10November while acceptance ran11November. Raw data and function preimage
are preserved in D:/PlaySpotReleaseDelivery/20261111/timer-fix.

## Backend correction

Forward-only migration20261111154848_booking_page_session_timing.sql adds
is_open_time/open_time_started_at/open_time_closed_at/open_time_pricing_snapshot,
server_now_utc and scheduled_start_utc/scheduled_end_utc to the existing JSON data.
PostgreSQL converts date+time using cashier_booking_timezone, branch timezone or
Africa/Cairo. End times crossing midnight advance one calendar day. Input signature,
existing fields/types, pagination and active-account/branch guard stay intact.
Function ACL, SECURITY DEFINER and search_path metadata compared equal before/after.
Whole-booking row digest unchanged by this migration. No financial writer modified.
Applied ONLY to marked synthetic local DB127.0.0.1:56822/API56821. No migration
ledger repair, hosted access or migration replay. Earlier historical duplicates intact.

CLI migration creation was attempted through existing WSL CLI and offline/pinned
npm CLI. Executable/cache failures prevented it. A unique current-UTC version was
explicitly checked locally before creating this reviewed migration file. No package
or production/client dependency upgraded.

## Client correction

SessionTimerReading is the common read-only interpretation for equipment cards,
live-feed timer boxes and Manage Session. Fixed remaining time counts down to zero;
after the booked end it shows a POSITIVE duration with localized Overtime label.
Open Time counts upward ONLY from its authoritative start, freezes at the canonical
closed timestamp when provided, and has no invented scheduled expiration. Missing
Open Time start or invalid schedule shows an em dash and unavailable state.

BookingModel maps new UTC instants and calibrates a display-clock offset from
server_now_utc. SessionClock uses an anchor and monotonic Stopwatch shared between
DTO calibration and the existing shared ticker. Wall-clock changes during the app
lifetime cannot jump timers. Resume uses elapsed real time instead of decrementing
cached seconds. Refresh/reconnect remaps the new server sample. Network transit can
introduce display sampling delay; billing continues to use server calculations.

The date parser rejects impossible calendar dates and malformed time values instead
of Dart normalizing them into invented timestamps. Legacy valid scheduled date/time
continues to work, including midnight rollover. Existing copyWith preserves clock
metadata. Existing shared ticker prevents rebuilding the whole room grid each second.

## Fixture correction and guard failures retained

Only two known synthetic active Lab bookings were refreshed to relative server time
(fixed starts15m ago/ends45m later, Open Time starts30m ago). Initial attempts rolled
back when generated period columns, numeric formatting and seed pricing metadata
changed. Guards were refined to compare temporal derived fields separately and
preserve all existing nonempty pricing snapshots and all financial values.

The imported seed had an EMPTY canonical pricing_snapshot on the fixed booking.
Normal backend triggers populated it during the successful synthetic refresh. Its
agreed100 total, hourly100 rate, payment/deposit/status fields remained unchanged.
The Open Time agreed snapshot retained hourly80 and its min/round/max settings.
Payment/movement/shift row counts remained unchanged. No collection/close/price RPC
called. Source fixture helper now refuses to move existing nonempty canonical
snapshots again; future overtime is expected and must remain visible. It is a
one-time repair for this imported fixture, not a general confirmed-booking editor.
The helper includes stronger ledger-hash comparison for future fixture use.

## Verification

- Real local Auth/RPC checks passed for owner response, Open Time flag/start/null
  close/snapshot, absolute UTC schedule, server time and unchanged100/0 totals.
- Cashier and restricted Staff calls against BranchB denied; anonymous read denied.
- Dart focused14/14 PASS, including fixed/zero/overtime, Open Time/close/missing
  start/future clock, device+5h correction, UTC offset/midnight, malformed date/time,
  missing schedule, native timer output, hidden/resumed/disposed ticker behavior.
- Initial analyses caught source/test lints; corrected final checks recorded below.
- No CI, hosted compatibility, Android or new financial settlement acceptance claimed.
- Genuine before image is the previously recorded authenticated649a53ec capture
  showing raw negative20h/18h clocks. Fixture timing was refreshed for AFTER images;
  this deliberate data correction is distinct from the actual contract/widget fixes.

Runtime source Dashboard86718abc5c097681aa730248030979c6b1244d7b.
Backend source5ab78415bb9bb5e2a1c740aaa20e05944e7c1e0c.
Protected local integration branchcodex/verified-integration-20261111 in independent
D:/PlaySpotWork/integration-20261111/dashboard and /mobile repositories.
Original/frozen/agent workspaces and Bridge untouched. Production remains HOLD.
## Corrected final flow and actual acceptance

Final browser verification showed the initial single-RPC repair was insufficient.
The live room grid uses BookingRealtimeDataSourceImpl.watchBookings ->
refreshingStream -> getBookings -> get_all_bookings_admin. Added uniquely versioned
20261111160807_live_session_timing_projection.sql for that RPC and
get_live_bookings_with_items. All THREE authorized reads now project the same fields.
No historical/applied migration was edited. Backend final610b784f0741b2cce269dfe3b84ee642ac53447c.
Actual owner Open Time data and cashier/staff foreign-branch denials were checked
on all3 routes, with anonymous denial also checked on the page RPC.

Final Dashboard runtime86718abc5c097681aa730248030979c6b1244d7b.
Build release PASS93.4s, no hosted configuration; bundle at
D:/PlaySpotReleaseDelivery/20261111/dashboard-timer-accepted/build/web.
JS SHA25616BA1AB5C96CDCE11E42C33E569722C375160063E7000B57A91BC880C3EA8FCD.
Final focused14/14 PASS1s; analyze passed with0errors/0warnings and1 informational
brace-style lint in tryCalendarDate. Full financial suite/CI not rerun for these reads.

Genuine final authenticated owner AR/EN screenshots inspected. Fixed VIP remaining
28:15 became27:58; PC Open Time elapsed46:44 became47:01, showing correct opposite
directions over17s. No Time Expired label on Open Time. Open Time total correctly
shows finalized on close, not a finalized0. No lifecycle/collection operation issued.
Saved after-live-en.png /after-live-ar.png and before-live-649a53ec.png, gallery.md
and exact artifact.json in D:/PlaySpotReleaseDelivery/20261111/timer-fix.

Fixture helper repeat verified as no-op once a canonical snapshot exists, preserving
its agreed schedule. Earlier rejected fixture attempts rolled back. Source helper
is a one-time imported-Lab repair. Re-seeding future scenarios requires the explicit
existing local Lab process, never automatic rewriting of confirmed booking snapshots.

P1 negative-countdown/Open Time classification is locally fixed and accepted for
these cases. Broader Live Operations Light Mode, new Open Time policy/button access
and Android gates remain separate. No hosted access, deployment, push or production
readiness inferred. Production remains HOLD.
