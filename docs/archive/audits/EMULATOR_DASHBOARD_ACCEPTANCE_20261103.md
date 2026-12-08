# Frozen RC interactive checkpoint — 3 November 2026

Status: **HOLD; partial interactive acceptance, incomplete marketing package.**
Mobile `fbd5b271c9fa34a2fa2b2b89e3c9fc2dd212a6f2`, Dashboard
`139ef002f5bdaf407c61962bc51591f8a68b9310`, backend discovery
`a92e9c53f082a011ef6331b4302978878f1d986c`, setup `61404a89`.
No runtime source changes or replacement builds in this checkpoint.

## Actually executed

| Check | Result | Evidence / limit |
|---|---|---|
| Frozen archive/source/public-key match | PASS | Existing frozen launcher/installer checks rerun after interruption; nine core services/internal network/loopback bindings verified |
| Android install/launch/connectivity | PASS | New separate PlaySpotRC20261102 AVD, API36 Google APIs x86_64,1080×1920; emulator-5580; install-r; explicit adb reverse tcp56821→tcp56821; local app ID com.playspot.client.local |
| Customer login/Home | PASS | Existing credentials typed through actual app UI; Arabic Home rendered; no Auth session injection |
| Discovery/matching lounge/room | PASS | Actual category tap filtered lounges; selected lounge displayed two matching rooms; Cards60 and Other90 displayed; activity preserved into scheduler |
| Server quotation | PASS | Actual scheduler→summary: one hour Cards EGP60, server hold countdown |
| Booking request persistence | PASS | Actual confirm button→request-sent dialog; read-only PG confirms booking3e14fee2-5f63-4cb8-b2dc-d8c0738d0c41, pending/unpaid,16:00–17:00, snapshot Cards mixed rate60, subtotal60, deposit required=false |
| Approval/collection of this request | NOT EXECUTED | Request-sent screen is not owner approval, collection, or completed play |
| History | PARTIAL | Existing upcoming booking shows activity/agreed60; newly submitted request not individually located/verified in history UI |
| Owner browser login/overview | PASS | Actual login, Arabic/English switch, overview and rooms loaded |
| Owner branch switching | FAIL / P1 | Header and shift switch to activity branch, but overview retains main-branch45-room metrics; live-booking load fails; Rooms still shows main-branch rooms and opens their edit form. Reproduced again after runtime restoration. No edit submitted |
| Cashier separate session | PASS | Owner logged out via dialog; cashier signed in using actual login form; role-specific navigation, live map, PC/console artwork, shift and walk-in dialog rendered |
| Cashier checkout/session mutation | NOT EXECUTED | Walk-in dialog cancelled; no new session/collection/refund executed through browser |
| Dashboard AR/EN | PASS, limited | Actual1366×768 RTL/LTR operations rendering;1920 override earlier produced incomplete sidebar rendering; not independently established as app defect |
| Mobile English/search/disabled/error/stale quote | PENDING | Arabic interactive slice only; earlier API tests do not replace these checks |
| Owner assignments/pricing modes/deposit UI | BLOCKED | Must fix branch-context defect before trustworthy owner configuration acceptance |
| Physical Android/hosted compatibility | BLOCKED / separate gates | No physical device; no hosted access authorized |

## Confirmed source evidence for P1

`top_bar_branch_switcher.dart` changes `LoungeCubit.selectedLoungeId`.
`dashboard_shell_content.dart` responds by switching Booking/Requests/Shift and
permissions to that ID. However `room_management_page.dart` resolves scope from
`LoginCubit.user.loungeId ?? userLounge.id` and listens only to LoginCubit. The
recorded user scope therefore stays on the original branch while header/other
providers switch. This proves a client context mismatch, not an RLS bypass.
Do not submit owner room changes under this contradictory header.

Next implementation: align the operational branch context across route providers,
room-management reads/writes, metrics and booking permissions; clear old scoped
data immediately and reject late responses. Test A→B, in-flight A response after B,
denied B and logout/login. Diagnose actual live-booking error separately. Preserve
server authorization; do not change a user's recorded membership to fake a switch.
No speculative one-line patch or frozen rebuild was made. This P1 remains open.

## Runtime interruption and recovery

During execution native emulator/tabs disappeared and local ports56821/51751
stopped. WSL distro was stopped. Preserved all disks. Registry BasePath verified
`D:/PlaySpotIsolated20261030/wsl`; restarted only its existing documented daemon
and loopback relay. Daemon identity remained
`a5425fa1-5622-4997-8e86-a80a06cec53d`, data-root `/var/lib/playspot-docker`.
Existing restart policies also resumed the old acceptance project; no cluster was
initialized, deleted, reset or migrated. Old project data/config were not altered.
Edge containers were not retried. Frozen launcher verification passed. Reused
the same new capture AVD, preserved its user data, and reinstalled same frozen APK.
Customer session persisted and active-session screen rendered, then Home.

## Authentic assets and validation

`D:/PlaySpotFilmCapture/RC-20261102-fbd5b271/Assets` contains actual PNG Android
screenshots, native JPEG browser screenshots, original33.10s1080×1920 Android
recording, and a30fps edit-compatible MP4 derived without changing duration/UI.
FFmpeg full decoding of the edit-compatible MP4 exited0 without error.
An initial pull occurred before recording finalized: that incomplete MP4 is
quarantined under QA and excluded from the index. A premature splash capture is
also explicitly rejected for marketing. Do not confuse filenames with success.

CONTACT-SHEET.html is the visual index. manifest.json records screen/language,
dimensions/source/hash; README selects usable review footage. QA evidence includes
the branch mismatch and sanitized read-only booking readback. All are synthetic,
pre-release and require owner approval before public use. No private credentials,
real customer data or hosted project URLs included. Runtime sibling is private,
contains emulator disks/auth cache and must NEVER be distributed.

No Dashboard MP4, pricing-management captures or completed collection footage yet.
Diagnostic fixture labels/placeholder venue artwork remain; no fixture display
changes were applied. Existing captured revenue/ratings are not commercial claims.
No source/financial defaults were changed merely to obtain prettier footage.

Original dirty D:/playspot_V2 AGENTS/handover and other worktrees preserved.
Both active source worktrees were clean61404a89/139ef002 before these docs.
No hosted requests, pushes, deployments, main changes or Play upload. No unrelated
Flutter/build suite reruns: compiled source unchanged. Production/public RC HOLD.
