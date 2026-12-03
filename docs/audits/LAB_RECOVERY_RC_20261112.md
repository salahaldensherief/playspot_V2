# Interrupted recovery and integrated RC checkpoint — 12 November 2026

Production and public release **HOLD**. All access was local synthetic only.

## Exact recovered state and preservation

Protected independent clones: Mobile/backend `c076add5`, Dashboard `61afdbcc`,
both `codex/verified-integration-20261111`, push disabled. Pending theme changes,
timer-test edits and acceptance helper were recovered, reviewed and saved.
Recovery copies/patches: `D:/PlaySpotReleaseDelivery/20261112/recovery`.
Original dirty Codex worktrees, generated macOS file, golden failure captures,
Antigravity untracked scripts/reports and both dumps remain preserved.
No reset, stash, history rewrite, remote action or historical migration edit.

Antigravity lab started at `51c95a6`, with untracked integrity/reproduction scripts,
reports and baseline. WSL scripts under `/opt/playspot-lab-p1-20261112` were reviewed
without rerunning their schema-dropping/reset procedures. Knowledge v2 untouched.
DeepSeek read-only heads now Mobile `8c2d2fd67e5a3cb7319d81c82ecb240b5d861086`,
Dashboard `7d0e9502585ee742e962a2d2c7e9050d6005aaed`: not imported; owner design
approval and regression review still required.

## Recovery truth and provenance

Private original backup: WSL `/opt/playspot-lab-p1-20261112/private/source-local-full.dump`,
3,133,201 bytes, SHA256 `5250caeb05999c1f74f0217e658126032a16b2d0d06be7a9d90ec2acebfcbc60`.
Fresh networkless PG17.11 restore with canonical roles and single transaction
reproduced the FK failure: orphan booking `e1008b08-e0d1-42fe-ae9f-1ac78146985e`
in `room_status_audit`. **Untouched original backup is NOT verified restorable.**
Earlier separate DB failure at pg_cron was not successful recovery either.

Derived baseline: same private directory `clean-lab-baseline-20261112.dump`,
3,133,773 bytes, SHA256 `ec8cc4ef8935ba643b15a65ab5a9ceed6ebe28a2daa2e2514d73b8b500e41665`.
Antigravity reconstructed three synthetic missing bookings, supplied artificial
historical prices/snapshots and retained all 35 audit rows. This is reconciled
TEST data, not recovery of original agreed bookings and not a real-data repair plan.
Never infer Production recovery from it. Neither archive was modified.

Safe replacement implemented in `tooling/acceptance/restore-fresh-lab.sh`.
Creates NEW containers/volumes, rejects existing names AND storage, verifies daemon
ID/data-root/archive hash, uses no network/ports, restores all role/grant metadata
and complete archive in one transaction. Old runtime/audit/financial evidence remains.
Daemon `a5425fa1-5622-4997-8e86-a80a06cec53d`, root `/var/lib/playspot-docker`, WSL
`PlaySpotAcceptance20261030` at `D:/PlaySpotIsolated20261030/wsl`.

Two database cycles passed: restore baseline → canonical cashier collection90EGP →
same-operation retry → replace with NEW baseline runtime. Names
`playspot-rc-cycle-20261112-1`, `-2`, `-3`; named volumes `<name>-data`, retained.
All **256** FKs scanned, validated; enabled triggers; unchanged agreed snapshot;
one9000minor movement, one payment and one shift entry; no duplicate on retry.
Each initial baseline29bookings/35audit/15movements/8payments/9shift entries;
after workflow16movements/9payments/10shift entries; third returns initial counts.
SQL verification uses authenticated cashier role/JWT context, not browser login.
Existing-container and existing-volume refusal tests passed. A reserved guard-test
volume and initial unsuccessful bootstrap container are retained, never pruned.

Lab commit `5d9e5e3103509d70eb5a63353f60b6ca7a45c3e6` disables the destructive seeder
before I/O, replaces reset wrapper with fresh DATABASE fixture creation and ignores
database archives in Git. Direct old-seeder execution fails closed. Existing API
targets remain unchanged: **two complete full-stack/API reset cycles are pending**;
database replacement is not misrepresented as full Supabase reset.

## Actual authenticated API and accounting acceptance

Antigravity restored nine-service stack `playspot-lab-p1-20261112`, internal network
`playspot-lab-p1-internal-20261112`, loopback API56921/PG56922/Studio56923/mail56924.
Source stack56821..56824 preserved. API helper never invokes reset afterward.
Actual GoTrue/PostgREST PASS on restored stack:

- Owner, manager, cashier, staff and customer authenticate/profile correct.
- Owner sees two assigned branches; branch B1room/0bookings.
- Branch A6rooms, baseline2active/1maintenance; room3zeroactivities.
- Customer holds/quotes/books room3 without activity: authoritative70EGP.
- Cashier starts/completes this booking; completion remains unpaid.
- Active Open Time completes with backend amount; UI does not collect or bill.
- Closed shift rejects collection; staff/customer reject checkout; staff self-escalation rejected.
- Proof before verification is unpaid; authorized synthetic deposit30 becomes partial;
  replay doesn't duplicate movement. No real transfer was performed.
- Completed booking4 cash90 collected once, identical operation replay returns same movement.
- Fresh cashier AND customer calls to unauthorized branch booking page return403/42501.

Independent SQL reconciliation on BOTH local stacks confirms booking4 one9000minor
movement/payment/shift row, booking5 one3000minor movement/payment/shift row.
All three timing RPC signatures, definitions, grants, definer context and function
configuration match source vs restored stack exactly (`restored-contracts.json`).
No migration reapplied or schema modified in either existing stack this task.

The daemon/session and relays stopped during final verification. Restarted only
the documented daemon after registry storage identity check; rechecked same ID/root,
resumed loopback relays. No CLI initialization/reset. Post-restart read-only
integrity PASS: **223** FKs involving public/private, all triggers enabled/no orphans,
30bookings/38audit/17movements/10payments/11shift entries, no checked ledger mismatch.
256 is exhaustive baseline including managed schemas;223 is application-scoped,
not contradictory suite counts. Timing/ACL comparison and403 denial repeated PASS.
Persistent daemon/relay process ownership remains a runtime reliability gate.

## Client fixes, tests and artifacts

- Mobile `3abc7d7a93f09f50da9fd0f550706454c0dcc171`: appearance/system/light/dark
  localized in both JSON files through AppStrings/AppText. No redesign/signing change.
- Dashboard `24a46a93ed5bf4b612c5cb06c639f8baf32e589a`: obsolete negative overtime
  assertion replaced with positive duration plus explicit localized overtime label;
  raw negative absent. Timer source remains `86718abc`, backend `610b784f` ancestor.
- `flutter test --no-pub`: **Mobile726PASS/3SKIP**, Dashboard**1464PASS/6SKIP**.
  Real final full runs, no failures. Prior full runs had one failure each; now resolved.
- Focused theme/conventions4PASS; equipment11PASS. No golden references updated.
- Mobile full analysis0issues190.3s; Dashboard affected-test analysis0issues33.6s.
  Touched Dart files formatted; helper Node syntax and shell syntax checks pass.
- Mobile release Web build PASS259.8s, explicit local56821 anon key only, offline
  CanvasKit. Private generated config outside Git. Artifact:
  `D:/PlaySpotReleaseDelivery/20261112/mobile-theme-verified/web`, mainJS SHA256
  `769BD6D87ACDE9A2434990D39B4A7AFAA5D3BA9C1843FBD70234B6A2CF005695`.
- Dashboard runtime unchanged by test-only patch; frozen accepted artifact remains
  `D:/PlaySpotReleaseDelivery/20261111/dashboard-timer-accepted/build/web`, JS SHA
  `16BA1AB5C96CDCE11E42C33E569722C375160063E7000B57A91BC880C3EA8FCD`.

Commands/logs/reports under `D:/PlaySpotReleaseDelivery/20261112`, helpers README
contains reproducible commands and limits. Evidence remains private local files.

## Acceptance and release gates

**VERIFIED:** database restore of DERIVED fixture, two database workflow/replacement
cycles, real authenticated API journey, checked financial invariants/permission
denials, full client test suites, source timing contract alignment and Web compilation.
**PARTIAL:** full Supabase replacement automation; authenticated UI end-to-end.
IAB browser attempt failed to attach its webview; tab list empty. No new screenshots
or visual acceptance claimed. Earlier real AR/EN timer captures remain valid evidence
for their recorded source/fixture only. Light/Dark and new design approval outstanding.
Physical Android not accepted; no new production AAB or Play authorization.

Next executable task: provision a NEW full-stack target from the verified derived
fixture without mutating either existing Lab; run two full API reset cycles there,
then resume real owner/cashier/Mobile UI acceptance with explicit source/backend
selection. Keep retired reset blocked. Review owner-approved design only afterward.
Production requires separately verified restorable real backup, hosted compatibility,
migration ordering/reconciliation, signing/identity/privacy/deletion/Console gates
and specific deployment/publication authorization. No hosted access this task.
