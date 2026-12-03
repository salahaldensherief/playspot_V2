# Local integrated RC checkpoint — 12–13 November 2026

Local evidence only. No hosted access, push, deployment, main merge or store action.
This report supersedes the PARTIAL full-service status in LAB_RECOVERY_RC_20261112;
it does not supersede the original failed-backup finding or approve visual design.

## Frozen source and artifacts

Both repositories: `codex/verified-integration-20261111`, independent protected clones.

| Component | Source | Frozen artifact |
|---|---|---|
| Backend + Mobile source | 7f8e12c4dc5402b94f4cf12959700aabc21aca8f | Backend changes applied only to the two new local stacks |
| Mobile Web runtime | d18164041602e0b25cd6696b11d0b9bc2f76e3dc | D:/PlaySpotReleaseDelivery/20261112/full-stack/mobile-d1816404/build/web |
| Dashboard Web | 5b38868700ad9f10fba4ccd71794c2cc0218d342 | D:/PlaySpotReleaseDelivery/20261112/full-stack/dashboard-5b388687/build/web |

Mobile runtime tree did not change in the subsequent backend/tooling commit7f8e12c4.
Do not describe its binary as rebuilt at that later commit.
SHA256 of `main.dart.js`:

- Mobile: `38703D531CE30788EE910856BE7AD6FD8626A17895C13E2C110D8674959DE7C1`.
- Dashboard: `B24A3753D84900B71490166BED142B0127198B910A484D5D446DB3E600A93694`.

Actual application entry points, not equipment previews:
Mobile http://127.0.0.1:51881/ ; Dashboard
http://127.0.0.1:51882/lounge-admin/live-operations . Both compiled explicitly for
API57121 using private, uncommitted local-public-key configuration outside Git.
Ports51871/51872 and older artifact directories are historical evidence, not this RC.
Dashboard5b388687 has built and widget-tested the corrected financial label; its
last actual browser-rendered predecessor was89206129. No final5b visual claim.

## Independent full-service recovery evidence

WSL PlaySpotAcceptance20261030, registry BasePath D:/PlaySpotIsolated20261030/wsl.
Dedicated Docker daemon ID `a5425fa1-5622-4997-8e86-a80a06cec53d`, root
`/var/lib/playspot-docker`, socket `/run/playspot-docker.sock`.
Existing Docker Desktop disks, old Lab clusters and backups preserved.

| New project | API / PostgreSQL / Studio / local mail | Runtime |
|---|---|---|
| playspot-full-rc-20261112-1 | 57021 / 57022 / 57023 / 57024 | /opt/playspot-full-rc-20261112-1 |
| playspot-full-rc-20261112-2 | 57121 / 57122 / 57123 / 57124 | /opt/playspot-full-rc-20261112-2 |

Both use new project-specific volumes/networks under the dedicated storage root.
Actual listeners127.0.0.1 only; Docker internal networks with no directly published
container ports. Loopback relays reach only those internal networks. Edge/analytics
excluded; no hosted callbacks, external email or real transactions tested/allowed.
Nine running services per project: DB/Auth/REST/Storage/Realtime/Kong/Studio/meta/mail.

Untouched original archive SHA256
`5250caeb05999c1f74f0217e658126032a16b2d0d06be7a9d90ec2acebfcbc60`:
original recovery FAILED on orphan room_status_audit FK. Derived archive SHA256
`ec8cc4ef8935ba643b15a65ab5a9ceed6ebe28a2daa2e2514d73b8b500e41665`:
two independent FULL service restorations and post-restore API cycles PASS.
The derived archive reconstructed3 synthetic bookings with artificial historical
prices/snapshots; it is NOT original-data recovery or a proven Production backup.

`tooling/acceptance/create-full-stack.sh 1|2` refuses existing directories/resources,
validates daemon/root/archive, saves fresh managed DB, replaces schemas ONLY in a
new empty disposable project, then restores reviewed dump transactionally. It does
not replay historical migrations. Current helper includes these reviewed additions
before consumers start:

1. Existing timer migrations20261111154848 and20261111160807 are already in baseline.
2. New20261112160000_bookings_realtime_publication adds bookings to the existing
   publication, requires RLS, changes no select grants/policies.
3. New20261112203000_open_time_policy_schema_compatibility removes the invalid
   `lounges.updated_at` assignment; preserves signature, actor/owner checks, bounds,
   SECURITY DEFINER/emptysearch_path and existing ACL.

No historical migration was edited/replayed/renamed; duplicate-version conflicts
remain separately gated. The final startup helper includes the second fix added
after original restores; do not claim a third fresh final-helper run occurred.

Two post-restore Auth/API cycles (`cycle1-api.log`, `cycle2-api.log`) cover5 roles,
two branches, room-first quote/booking, no-deposit cash booking, session lifecycle,
Open Time, closed-shift denial, verified deposit30 separate from proof, cash90 and
idempotent replay, unauthorized collection/escalation rejection. All9 groups PASS.
Actual Dart Supabase service probes also PASS1 each: real Auth, PNG proof upload /
download, booking realtime start/end events, quote70, canonical collection7000minor
and receipt replay. Initial failed probes retained; final logs are
`cycle1-services-final.log`, `cycle2-services-retry.log`.
No reset after evidence collection.

Read-only state checks on BOTH stacks PASS256FKs each, enabled triggers, zero
checked payment/movement/shift inconsistencies, no occupied-without-active,
bookings RLS+publication, anon denial, cashier/customer other-branch403/42501.
Three timing RPC signature/body/ACL fingerprints match between stacks.
Daemon/relay processes stopped during tool transition on13November. Resumed ONLY
the exact existing dedicated daemon after registry check; ID/root unchanged,
existing containers recovered automatically. Reconciliation/Auth denials PASS again
(`integrity-post-restart.log`, timestamped integrity JSON). No restore/reset/prune.

## Genuine interactive evidence and remaining gap

All accounts/data are synthetic. Same API57121 used by both real applications.

- Customer legitimate login/profile/phone input → Home → lounge → no-activity room
  → quote70EGP → Cash → request sent. Booking
  `11cb58ab-65cb-4ad1-a884-5fb003b48356` appeared and was approved in Dashboard,
  still unpaid. It has NOT completed the entire UI lifecycle/receipt journey.
- Separate earlier API-probe booking e7d67fcd ended and collected70 through real UI.
  Do not join these different records into a fabricated single E2E success.
- Latest rendered Dashboard89206129: cashier Open Time PC2 button enabled after
  legitimate owner policy RPC + cache fix. Active sessions3→4, elapsed clock increased.
  End and Calculate returned room available, count3, completed/unpaid40EGP. Separate
  Confirm cash changed payment state to paid.
- Read-only verification of that UI record
  `497263d4-1a17-4db0-88a3-ef9ab614a2d1`: one collection4000minor, completed payment40,
  linked shift40 (`open-time-browser-ledger.json`), persisted after restart.
  No external money moved. Browser duplicate submission not re-exercised; canonical
  API replay independently passed in each restored stack.
- Owner Open Time setter originally failed42703 due nonexistent updated_at. New
  migration fixed it;16 rollback-only authorized/denied tests PASS across both
  stacks. Synthetic owner then enabled cycle2 via real RPC; min30/round15/max360
  unchanged. Dashboard cache had separately lost the field;89206129 fixes/versioned it.
- Real completed/unpaid40 appeared under “Shift Revenue”: proven presentation bug.
  5b388687 now explicitly labels it displayed completed booking VALUE (AR/EN),
  without changing sums, financial rules, grants or collection behavior.

Screenshots root: D:/PlaySpotReleaseDelivery/20261112/full-stack/screenshots.
All are authenticated LOCAL synthetic data, not hosted integration. Exact metadata
in `capture-manifest.json`. New Dashboard captures89206129, cashier, AR/Dark,
1036×702: `dashboard-89206129-open-elapsed-ar-dark.png` and
`dashboard-89206129-open-ended-unpaid-ar-dark.png`. Subsequent paid state was
observed in actual UI text and verified in DB, but has no newly saved paid screenshot.
Earlier Mobile Home/room/quote/request captures are labelled with their earlier
runtime revisions; do not claim they verify the last closing-minute fix visually.

Browser capability was removed mid-task. Do not retry unavailable tools or use
unapproved alternate automation. Last Mobile d181 rendering showed valid positive
overtime; Back action had no confirmed result before tool removal, no new Mobile
booking submitted. New customer→receipt UI acceptance remains BLOCKED.
Live map/manage financial summary currently shows collected/due “Not confirmed”:
Booking model lacks verified net-collected/due amounts. Safe unknown is not full
financial presentation acceptance. Must trace authoritative read fields before
adding them; never derive collected money from proof, completed status or total.

## Verification actually run

Commands run from protected clones, no CI invoked:

| Check | Actual result |
|---|---|
| Mobile `flutter test --no-pub` final source | 729PASS /4SKIP (`mobile-frozen-suite.log`) |
| Dashboard `flutter test --no-pub` at89206129 | 1470PASS /6SKIP (`dashboard-frozen-suite.log`) |
| New financial label widget EN/AR at5b388687 | 2PASS (`completed-value-tests-retry.log`) |
| Slot midnight/closing-minute/selection | 9PASS |
| Cache policy + branch policy | 6PASS |
| Open branch policy + layout | 18PASS |
| Owner policy PG authorization | 16PASS, rollback only |
| Full service Dart probe on each fresh stack | 1PASS per stack |
| Mobile full `flutter analyze --no-pub --no-fatal-infos` | 0errors/warnings,3style infos |
| Dashboard full analysis at89206129 | 0errors/warnings,1style info |
| Touched financial-label `dart analyze` | 0issues |
| ReleaseWeb Mobile d181 / Dashboard5b | PASS149.7s /179.8s |

Web build command for each: `flutter build web --release --no-pub
--no-web-resources-cdn --dart-define=FLUTTER_WEB_CANVASKIT_URL=canvaskit/
--dart-define-from-file=D:\PlaySpotReleaseSecrets\rc-full-stack-20261112.json`.
No dependency upgrades or golden updates. JS Web succeeds; existing audioplayers /
get_storage Wasm dry-run incompatibility warnings are not a successful Wasm build.
Initial service/test harness failures retained, corrected final results explicit;
new label test initially lacked required ShiftState status, then pumpAndSettle
timed out on repeating live badge. Corrected harness now bounded pumps and passes.

`dart format --output=none --set-exit-if-changed lib test` actually ran in both:
Mobile744files checked,7 pre-existing formatting differences; Dashboard1188files,
10 pre-existing differences. This whole-tree formatting gate is NOT PASS. No files
were changed by this check. Touched formatting and `git diff --check` pass; unrelated
legacy/theme formatting was preserved instead of expanding this functional change.

Original9skips: Mobile3 explicitly gated local fixture/config tests, including old
realtime test using legacy complete_booking_payment; no blind rerun with canonical
financial fixtures. Dashboard4 gated financial/activity-stage tests, plus2 opt-in
legacy tests HARDCODE Production and MUST stay disabled. New Mobile service probe
is4th default skip without explicit target, but explicitly ran/passed twice.
New service probes do not replace every detailed old refund/no-deposit test.
ADB `devices`: empty list13November; no device security/trust modifications.

## Verdict and precise next action

- LOCAL FUNCTIONAL RC: **BLOCKED** — same-record cross-client UI journey unfinished,
  live financial summary amount contract incomplete.
- VISUAL DESIGN APPROVAL: **BLOCKED** — owner has not approved DeepSeek direction;
  full final-build Light/Dark EN/AR and contextual Knowledge/tour matrix incomplete.
- ANDROID ACCEPTANCE: **BLOCKED** — no authorized device; local .local APK is not
  production identity or Google Play artifact acceptance.
- PRODUCTION RELEASE: **HOLD** — verified real recovery backup, hosted schema/
  function+ledger reconciliation, migration rollout/recovery compatibility,
  public-backend distribution/privacy/deletion/Play/signing gates remain unresolved.

Next: restore approved browser capability or owner manual acceptance. In Mobile51881
create ONE fresh eligible room/time booking (optional activity); no phone/auth bypass.
In Dashboard51882 approve, start, manage, end, separately collect, save receipt;
verify THAT SAME booking's canonical ledger and duplicate retry. Honor existing
occupancy; do not reset stale fixtures or terminate unrelated sessions to force it.
Then complete financial read-field presentation and targeted tests, final language/
theme/help matrix. Preserve every old artifact and all local changes. No hosted
operation or delivery is authorized by this report.

Manual synthetic login credentials are ready at
`D:/PlaySpotReleaseSecrets/rc-full-stack-20261113-accounts/LOCAL-RC-TEST-ACCOUNTS.txt`.
The NEW directory disables broad inherited ACLs and grants current Windows user,
System and Administrators access. Credentials copied from existing private restored
accounts; no users recreated, passwords reset or service keys included. Old
`C:/Users/salah/OneDrive/Desktop/LOCAL-TEST-ACCOUNTS.txt` did not match this restored
stack and was left untouched. Do not send credentials in chat or commit them.
