# Activity feature freeze and release-candidate gates — 2 November 2026

## Final delivery — use fbd5b271 artifacts

Mobile `fbd5b271c9fa34a2fa2b2b89e3c9fc2dd212a6f2`, backend `a92e9c53`,
Dashboard `139ef002` unchanged. Final review reproduced and fixed an unintended
denial of valid multi-room selections across display-section filters. Shared
discovery predicate preserves those choices while blocking stale/nonmatching
activities.35 focused state/selection/race tests, affected analysis, format728 and
real guest/customer-to-canonical-quote phase passed after the fix. Earlier80 and
overlapping12 results retained; no repeated unrelated SQL/Dashboard suites.

Delivery: `D:/PlaySpotReleaseDelivery/20261102/final-local-rc-fbd5b271`.

| Final file | Bytes | SHA256 |
| --- | ---: | --- |
| PlaySpot-1.0.0+1-fbd5b271-LOCAL-ONLY.aab | 81,059,447 | 42a693d7d727efd8b405d9287715904bbd6d580b774f4c80afcc41c6e74923d0 |
| PlaySpot-1.0.0+1-fbd5b271-LOCAL-ONLY.apk | 84,058,010 | 0b5694b76ba621dcd1bc3c8bd310ba5397889eb1ae9cbf8d2bff8e767c2b0177 |
| Mobile-Web-fbd5b271-BUNDLED-LOCAL-ONLY.zip | 26,659,888 | 3a01154321c0b360c65c592ad9f19c6bdf599f29e1bf7948018fd77e9747a4be |
| Dashboard-139ef002-BUNDLED-LOCAL-ONLY.zip (reused) | 16,818,935 | 85e4bbd010fe408fed388eda39b3d38300b37b6c159d30c0e1c0c990848cf6ce |

Fresh AAB94.4s/APK11.6s/Web117.0s; actual final certificates/signatures, manifests,
bundletool, CRC, static16KB and compiled configuration/secret checks passed.
JAR warnings retained; all loopback LOCAL-ONLY, .local Android identity. Source
preflight at a92e9c53 reused: `git diff a92e9c53 fbd5b271 -- supabase/migrations`
is empty;11 new migrations and the same historical collisions. No schema/source
baseline re-export, migration replay or hosted access. Exact final JSON evidence:
activity-final-local-rc-android-20261102.json and activity-final-local-rc-web-20261102.json.

| Gate | Decision / exact next action |
| --- | --- |
| Isolated local RC testing | GO: use final package, synthetic accounts and API56821. |
| Feature interactive acceptance | HOLD: actual owner/customer/cashier browser and authorized Android device journey, AR/EN; current device count0. No automation bypass. |
| Google Play internal testing | HOLD: authorize a reachable compatible synthetic backend/config (Auth/API/Storage/necessary Edge, non-production OAuth/FCM), actual normal-identity AAB/version, reviewer/policy/device evidence; then explicit upload authorization. Never upload these .local bundles. |
| Production rollout | HOLD: verify restorable backup and effective hosted compatibility, review ordering/history conflicts before any separately authorized rollout. Production backup is a Production gate; isolated testing does not require Production data. |

No CI/interactive UI/device/store acceptance claimed. Earlier source/artifact
records below are historical and remain preserved. New features/Bridge are frozen.

## Latest source/artifact continuation (supersedes earlier packaging source below)

Mobile/backend `a92e9c53f082a011ef6331b4302978878f1d986c`; Dashboard unchanged
`139ef002f5bdaf407c61962bc51591f8a68b9310`. Fixed a confirmed final customer-flow
gap: discovery IDs now survive results -> lounge -> eligible room -> existing
booking selection/quote; correct selected/from activity-rate previews, explicit
All reset and refresh retention. Additive local-only migration
20261102211000_activity_discovery_selection_context.sql; no financial write change.
See ACTIVITY_DISCOVERY_CONTINUITY_20261102.md for focused evidence and commands.

Mobile80 tests passed; final overlapping12 passed, affected analysis clean after
three full-analysis style infos fixed, format728 unchanged. New10 discovery SQL
groups and existing13 finance/refund groups passed. Actual guest/customer API/
presentation-state selection -> quote60/deposit0 passed; hold released, no booking
or collection. Dashboard45 and earlier functional-gate results reused unchanged.

New delivery: `D:/PlaySpotReleaseDelivery/20261102/discovery-continuity-a92e9c53`:

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| PlaySpot-1.0.0+1-a92e9c53-LOCAL-ONLY.aab | 81,055,692 | 4b377688a73da928cf0726c810163b80712ddd4a0c99a24c4dbc4dd544916791 |
| PlaySpot-1.0.0+1-a92e9c53-LOCAL-ONLY.apk | 84,058,010 | 0bf0f8cce53030ec91a8103dc4afd0375b1e1923e6eac57495f32d45965a024a |
| Mobile-Web-a92e9c53-BUNDLED-LOCAL-ONLY.zip | 26,659,763 | 6d9d8752e96f5eaf1d6af71305d6243e3fd7b6cd4dcb24e0253160cea33bf4f0 |
| Dashboard-139ef002-BUNDLED-LOCAL-ONLY.zip (reused) | 16,818,935 | 85e4bbd010fe408fed388eda39b3d38300b37b6c159d30c0e1c0c990848cf6ce |

Fresh AAB110.1s/APK13.0s/Web122.2s succeeded. Actual certificate/bundletool/ZIP/
manifest/APK v2/static16KB/security checks passed; JAR warnings preserved. All are
loopback LOCAL-ONLY, Android .local identity; public build/upload remains blocked.
ADB enumerated zero devices. Reports: activity-discovery-android-artifacts,
activity-discovery-web-artifacts and activity-discovery-source-preflight JSONs in
the existing evidence directory. Source preflight exit1 is expected HOLD,11 added
migrations, same two historical collisions, no hosted baseline/recovery proof.

Local implementation/API gate closed; browser/device feature acceptance remains
pending. No hosted access/CI/push/deployment/store action. The acceptance and public
release gates below remain mandatory; do not rebuild/retest unchanged artifacts.

**GO: isolated local RC stabilization. HOLD: accepted feature/public RC/Production/Play.**
The implementation is connected across both clients and the canonical backend.
Actual Auth/API evidence is not interactive UI acceptance, external bank evidence,
or compatibility with a hosted database. No hosted connection, push, deployment,
main merge, migration repair or store operation occurred.

## Source and verified gates

| Area | Local source / result |
| --- | --- |
| Branch cashier isolation | `6393167f`: obsolete global unique removed, existing branch-scoped unique retained; active/profile/Auth checks.14 PG groups passed. |
| Activity Open Time | Backend `833bc9b0`, Dashboard `5390632a`: canonical shared start, immutable rate/rounding/max snapshots, true running state, actual close timestamps, separate collection.19 PG +5 authenticated concurrent API groups passed. |
| No-deposit activity/session | Backend `a847effedddd7e80b96c35b3f0d067fe6e7b27f5`, Mobile `764d40f98b389d8b46f37eee14e94aaa5bfeb22d`, Dashboard `139ef002f5bdaf407c61962bc51591f8a68b9310`: explicit postpay agreement, quote/confirm/start/complete/unpaid/final verified transfer.31 rollback-only PG groups passed. |
| Actual client journey | New synthetic branch: actual Dashboard owner configuration -> actual Mobile quote60/deposit0/confirm/retry -> actual Dashboard page/live read/start/close/final transfer/lost ACK/retry -> actual Mobile history. Four Dart phases passed. Four independent ledger/concurrent API groups passed: one payment/movement/shift60, commission9, lounge51. |
| Combined backend regression | Installed-schema pricing28 +finance/refund13 +branch14 +Open Time19 passed. No old migration replay or heavy fixture rebuild. |
| Mobile regression |46 tests passed: activity DTO/filter/selection/history, postpay confirmation taps AR/EN, quote refresh, holds/lifecycle and Home layouts. |
| Dashboard regression |45 tests passed: canonical receipts/no-deposit eligibility, Open Time, owner pricing/room save/equipment/selector, branch permission writes, blind close identity. |
| Format / analysis | Mobile727 and Dashboard1149 files unchanged. Both full flutter analyze --no-pub --no-fatal-infos clean. Earlier temporary test compile/lint errors were corrected before these results; they are not passing evidence. |
| Android privacy | `fd11bdc0d054ac4a512900555df7f5540b3eac49`: remove five advertising permissions inserted by facebook-core18.1.3. Existing advertiser collection is disabled; no advertising API is used. Final AAB manifest confirms absence. Dependencies/OAuth/identity unchanged. |

No device catalogue was duplicated. The canonical room primary-key record has one
nullable scalar device_type and one equipment configuration; tournament_stations
is tournament allocation. No-device rooms remain legitimate. Room save/equipment
regressions and actual owner pricing/configuration preserved unrelated settings.

Manual final electronic settlement is intentionally restricted to completed,
explicitly agreed no-deposit activities with no prior collection. Partial/mixed or
historical final electronic settlement requires reconciliation; never fall back
to legacy approval. Existing deposit + partial/final canonical cash remains
supported. A verified electronic refund10 preserves net50/commission7.50 and
links the reversal to the shift, while gross transfer collections remain60; it
does not create a cash drawer expense. Cancellation alone never returns money.

## Reproduce focused verification

Use only the preserved synthetic stack: API127.0.0.1:56821, PG17.11 port56822,
WSL PlaySpotAcceptance20261030, daemon a5425fa1-5622-4997-8e86-a80a06cec53d,
root /var/lib/playspot-docker, disk D:/PlaySpotIsolated20261030/wsl.
All host ports bind loopback; internal Docker network and recovery assets remain.
Set PLAYSPOT_TEST_RUNTIME to the preserved pinned pg runtime, not a hosted URL.

`node tooling/dev-stack/no-deposit-activity-contract.mjs PRIVATE REPORT --installed-local`
is rollback-only and never applies migrations. Repeat the installed-schema suites
activity-booking-contract.mjs, activity-financial-integration.mjs,
branch-permission-contract.mjs, activity-open-time-contract.mjs only after relevant
changes, with the same arguments. Exact migration dependency order and opted-in
Dart phase commands are in tooling/dev-stack/README.md. Reports under the existing
evidence/dev-consolidation-20261031 directory distinguish each evidence level.

Mobile final command:

```powershell
flutter test --no-pub test/widgets/activity_booking_widgets_test.dart test/unit/cubits/checkout_cubit_test.dart test/unit/cubits/booking_hold_contract_test.dart test/unit/cubits/my_bookings_disposal_test.dart test/unit/models/activity_pricing_contract_test.dart test/unit/models/room_activity_decoding_regression_test.dart test/unit/datasources/room_activity_filter_contract_test.dart test/widgets/home_header_layout_test.dart
```

Dashboard final command:

```powershell
flutter test --no-pub test/features/bookings/no_deposit_transfer_contract_test.dart test/features/bookings/verified_deposit_contract_test.dart test/features/bookings/open_time_start_response_test.dart test/features/bookings/open_time_completion_response_test.dart test/features/bookings/atomic_cash_checkout_contract_test.dart test/features/rooms/room_activity_pricing_test.dart test/features/rooms/room_resource_type_save_test.dart test/features/rooms/room_activity_selector_test.dart test/features/permissions/permission_write_scope_test.dart test/features/shifts/blind_close_identity_contract_test.dart
```

Both: `dart format --output=none --set-exit-if-changed lib test`, then
`flutter analyze --no-pub --no-fatal-infos`. CI was not run or claimed.

## Release artifacts and identity

External delivery directory: D:/PlaySpotReleaseDelivery/20261102/feature-gates-764d40f9.
Keep earlier artifacts/logs; final Android files include fd11bdc0 in their names.
Built with existing protected upload signing, not debug signing:

```powershell
flutter build appbundle --release --no-pub --android-project-arg=localAcceptanceBuild=true --dart-define-from-file=.env.dev-local.json
flutter build apk --release --no-pub --android-project-arg=localAcceptanceBuild=true --dart-define-from-file=.env.dev-local.json
```

Final AAB81,043,703 bytes, SHA256
`a1993e5818ade4b37805cf6317438b3206dbf9f750b8648bac9d58ae33a49c24`.
Final APK83,992,474 bytes, SHA256
`21e8f1dcff253101cc43c9f81adbf137d5418073c04f4332366b8df5663f480c`.
Both LOCAL-ONLY, com.playspot.client.local,1.0.0+1,min24/target36/compile37;
Firebase provider disabled, debuggable=false, backups disabled. Actual AAB and
APK certificate matches upload SHA256
`f3092ce67a6e3102eabe68c9ba9271789f88c5ef92b92b4a45ea142d7cd85b83`.
Established normal applicationId remains com.playspot.client. No key rotation,
private-key exposure or application identity change. key.properties/config ignored.

Official bundletool1.18.3 download digest independently matched GitHub's SHA256;
validate exited0. AAB ZIP CRC and unique entries passed; APK v2 signature and
zipalign -c -P16 passed. Eight64-bit native libraries' ELF PT_LOAD alignments
passed >=16KB; bundle config requests PAGE_ALIGNMENT_16K. These are static checks,
not a16KB runtime test. jarsigner JarFile verification passed but reports
self-signed/no timestamp and JarInputStream entry-order warnings; retained in
external logs. Split APK generation/installation and actual Play validation were
not executed. Never describe this local AAB as ready to upload.

Full main.dart Web builds passed in both clients. Release bundling uses:

```powershell
flutter build web --release --no-pub --no-web-resources-cdn --dart-define-from-file=.env.dev-local.json
```

Final Dashboard source139ef002 build151.2s: Dashboard-139ef002-BUNDLED-LOCAL-ONLY.zip,
16,818,935 bytes, SHA256 `85e4bbd010fe408fed388eda39b3d38300b37b6c159d30c0e1c0c990848cf6ce`.
Mobile sourcefd11bdc0 build188.3s: Mobile-Web-fd11bdc0-BUNDLED-LOCAL-ONLY.zip,
26,658,976 bytes, SHA256 `5ab5ebcaf0ff16de4435376d968f68b8f19ac2711e7814fadc975098b214e43d`.
Bundled CanvasKit verified. Final archive metadata is in rc-web-artifacts-20261102.json
and individual file inventories in the external delivery directory.
Public anon config is intentionally embedded;
server key and known hosted Supabase endpoints are absent in checked compiled
payloads. This does not prove that every third-party feature is accepted at runtime.
Current build warnings: optional Wasm incompatibility in get_storage/audioplayers,
Mobile optional Cupertino font reference and future KGP migration notice. No
dependency upgraded; current JS/release Android builds succeed. Verify affected
icons/OAuth/FCM in the manual gate before public RC.

## Exact remaining acceptance and Google Play steps

1. **Local interactive acceptance:** attach an authorized Android device (current
   adb enumeration: zero connected/authorized/offline/unauthorized), then use
   adb reverse tcp:56821 tcp:56821 for this LOCAL-ONLY APK. Install only that local
   application ID; never replace the real identity with a local final deliverable.
   Use the private Desktop synthetic credentials. Select Dashboard profile
   **PlaySpot Dashboard - Consolidated dev (Chrome)** on this review branch.
   Exercise owner pricing/disabled activity; customer discover/game/search/quote/
   stale refresh/confirm/history; cashier correct branch, denied branch/revocation,
   deposit and no-deposit start/close/collection, retry, refund. Check AR/EN,
   keyboard/large text and operational 6/20/40 layouts. Browser automation remains
   previously blocked; it was not retried or bypassed. Record real interaction,
   not additional unit tests. Do not execute real bank transfers.
2. **Public testing backend decision:** explicitly authorize a reachable isolated
   compatible environment with synthetic accounts, Auth redirects, Storage and
   necessary Edge contracts, plus non-production OAuth/FCM configuration. Loopback
   is unavailable to Play reviewers/testers. No hosted target was selected or
   contacted. Do not weaken local guards or fill config with Production/Staging.
3. **Backend recovery/compatibility gate:** verified restorable backup, independent
   effective schema/signatures/grants/RLS/trigger comparison, ordered reviewed
   forward changes on an isolated matching restore and ledger reconciliation plan.
   Two historical duplicate version pairs are preserved. Source preflight exits1
   HOLD with DUPLICATE_MIGRATION_VERSIONS and NO_VERIFIED_HOSTED_BASELINE_OR_RECOVERY.
   This is expected, not a passing release check. No raw directory replay/repair.
4. **Actual app AAB:** after the selected backend/config and review gates are ready,
   build with normal com.playspot.client and existing upload key, explicit ignored
   public configuration and appropriate monotonic versionCode. Do not ship .local
   or copy the old Production-HOLD AAB. Validate bundle, actual certificate, SDK,
   native page support, generated splits, OAuth redirects, background/notification
   permissions, cold start/restart/offline/retry and real-device journey. Google
   Play App Signing is a separate first-submission setup; existing key is upload key.
5. **Play setup — owner evidence still needed:** complete developer verification,
   reviewer access to synthetic test backend (no owner/customer private credentials),
   store AR/EN copy/screenshots/icon/contact, privacy URL, Data safety including
   identity/contact/location/proofs/diagnostics/SDK data, retention and actual
   account deletion plus functional external deletion-request page; content rating,
   target audience, ads and app-access declarations. Physical lounge service
   reservations must be described accurately; any future in-app digital goods
   require a separate billing-policy review. No legal declaration was invented.
6. **Only after explicit upload authorization:** start internal testing, inspect
   prelaunch reports and complete required closed testing where the account is
   subject to it. No Play Console operation was performed.

Official references checked2 November2026: [target API](https://developer.android.com/google/play/requirements/target-sdk)
(new/update API36+), [bundletool](https://developer.android.com/tools/bundletool),
[16KB](https://developer.android.com/guide/practices/page-sizes),
[account deletion](https://support.google.com/googleplay/android-developer/answer/13327111),
[testing](https://support.google.com/googleplay/android-developer/answer/14151465)
(covered new personal accounts require12 continuous opted-in testers for14 days
before applying for Production access; internal testing is distinct),
[payments](https://support.google.com/googleplay/android-developer/answer/10281818).

**Next engineering action:** interactive local two-client/physical-device acceptance
of the frozen source above; fix reproduced regressions only. Public RC remains
blocked on explicit compatible reachable backend, recovery/schema gates and policy/
device evidence. Do not start Bridge or more features while these gates are open.
