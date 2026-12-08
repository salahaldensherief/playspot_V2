# Backend consolidation: executable gates and forward-only plan

Security follow-up: local source ef83a85d and new delta 20261101133717 close the
live-read account/scope gap on the isolated stack; 23 PostgreSQL cases and 4 mocked
Dashboard caller cases passed. See [exact scope/evidence](LIVE_BOOKINGS_ACTIVE_ACTOR_20261101.md).
The older gap description below records the pre-fix finding, not current local
status. The local manifest now has 14 deltas and Git additions are 100. Original
99-file evidence, both duplicate identities and recovery/hosted gates are preserved.

Local source preparation only. No hosted reads, migrations (including local
migration execution), ledger repair, push, main change, deploy or Edge restart in
this task. Preserve launcher commit 28452157 and all recovery assets.

## Pinned inputs and extent of review

Mobile source HEAD at review: 28452157c30eda2367565d87ee24d8e8f6905177;
runtime/backend source remains 50cc1ce2. Comparison main is
34e0366ee1e7e5158e41db1ace715efc7b30c1e9, not a verified live release.
Dashboard local dev remains 11d0c740341c6aad529e2b9ddb5da86be4f70d8e.
Read the existing Production gap report and recovery inventory, not a new backup
search. [Machine-readable source review](evidence/dev-consolidation-20261031/backend-source-review-20261101.json)
fingerprints all 116 SQL files, identifies all 99 Git additions and declaration
hints. These are structural source checks, NOT line-by-line certification of 99
migrations, a semantic SQL parser, hosted missing-file counts or effective catalog.

Reproduce offline from Mobile root:

```powershell
node --test tooling/release/backend-source-preflight.test.mjs
node tooling/release/backend-source-preflight.mjs . 34e0366ee1e7e5158e41db1ace715efc7b30c1e9 --check
```

The second command must exit **1 / HOLD**. It cannot approve a release even if
filenames become unique: hosted baseline/recovery are unknown. It performs no
database/CLI/network call. Do not substitute it for the compatibility gates below.

## The two version collisions: actual scope and resolution

| Version | Contract A | Contract B | Actual source conflict |
| --- | --- | --- | --- |
| 20260927000010 | real_booking_holds: booking_holds table/indexes/RLS; acquire_booking_hold, release_booking_hold, verify_and_hold_slot, private.guard_booking_against_active_holds and trigger | referral_claim_contract: claim_referral_code(text), auth email confirmation and idempotent award_points calls | Same migration identity, different objects. Neither is a replacement for the other. No shared declared function names. |
| 20261021120000 | extension_approval_is_not_collection: approve_booking_extension(uuid,numeric,text), extend_booking_session(uuid,integer,numeric); liability change without collection | live_session_read_contract: get_live_bookings_with_items(uuid), get_all_bookings_admin(uuid,text,integer,integer,text,text,date); schedule/payment/notes read payload | Same migration identity, distinct write/read contracts. Applying one does not prove the other exists. |

Both pairs are already versioned source. Preserve filenames, original bytes and
history. A new timestamp alone does not repair historical ledger ambiguity.
Do not concatenate/replay either pair, delete a sibling, edit old definitions,
add a ledger row or mark either applied from its numeric version alone.

After separately authorized recovery and catalog acquisition, complete **four
definition rows**, one per file, with original source hash, ledger name/statements
where available, current object definitions/signatures/ACL/trigger/policy evidence
and classification: matching, superseded, missing, incompatible or unknown.
For each pair:

1. Matching/superseded objects: preserve them; no replay. Record which later
   definition superseded which source and why its current contract is compatible.
2. Missing objects: create a NEW uniquely versioned, minimal forward delta from
   the selected final contract, not a copy of the old migration. Include reviewed
   dependencies, explicit precondition checks and authorization/response tests.
3. Incompatible/unknown: stop that delta. Resolve the exact preimage; never use
   IF NOT EXISTS as proof of compatible shape or drop an unknown overload.
4. Keep a separate immutable historical-to-forward mapping. A later migration
   ledger reconciliation is a separate reviewed/authorized operation, not a side
   effect of deployment or this plan. Ordinary folder-wide db push remains HOLD.

The local 13-delta manifest selected only extension_approval at the second
collision; the checkpoint may already supply other objects. That local success
does not resolve either hosted identity. The first collision's holds definition
is also superseded by later occupancy/active-actor changes: replaying it alone
could remove those later checks.

## Additional confirmed source contract gap (P1; not yet fixed)

Latest get_live_bookings_with_items is defined in
20261021120000_live_session_read_contract.sql. Its SECURITY DEFINER authorization
has an unconditional lounge.owner_id=auth.uid() branch, without an active/banned
actor check. Adjacent get_all_bookings_admin explicitly calls
private.require_active_booking_actor(). That helper checks profile active and
not banned, and existence of auth.users. Thus a disabled owner with a still-valid
JWT has a source-level path around the live-read account check. No current hosted
vulnerability or executed database reproduction is claimed.

The older live_booking_read_permissions fixture exercises the older migration,
with no active/banned columns in its fixture; its green result does not test this
latest account-revocation path. Next implementation: add a uniquely versioned
forward guard for the final live-read contract, preserve payload/signature and
grant scope, audit direct owner RLS paths, and test inactive/banned/deleted-auth,
anonymous/null permission results and wrong-branch actors against the final chain.
Do not edit the colliding historical file to hide this gap. No SQL was applied
or an unverified security patch labelled fixed in this task.

## Dependency-ordered change-set preparation

This is a dependency graph for candidate final definitions, NOT a command to apply
the historical files. Determine each actual missing delta from the approved preimage.

| Stage | Required source contract / input | Must pass before next stage |
| --- | --- | --- |
| R0 recovery | Full consistent database + Auth data/roles/extensions + separate Storage bytes and private config recovery inventory | Offline restore rehearsal and coverage gates below; stop without them |
| R1 preimage | Effective catalog, ledger rows, functions with identity arguments/defaults/return types, ACL/owner/search_path, triggers, RLS and policies, enums/constraints/indexes, Auth settings, Storage metadata, Edge versions | Four collision mappings classified; schema fingerprint and exact client source pinned; no unknown required prerequisite |
| D0 authority | Active actor helper, canonical lounge authority, owner permission boundary 20261025151217, role templates/overrides and narrow grants | Disabled/revoked actors, direct DML, wrong branch and delegation denied; owner legitimate flows retained |
| D1 lifecycle/pricing | Holds/capacity guards, quote/create, server timestamps/Open Time, start-before-collection 20261016211005, extension liability-only final definitions, final live/admin reads | Hold expiry/concurrency, snapshots/rounding/max duration and start/end assertions; completion/extension never imply collection; resolve live-read P1 |
| D2 cash receipts | Shift/custody 20261011065428; partial correction 20261025000001; atomic checkout 20261025101139 | Owned open shift; NULL authoritative remainder; amount-vs-percent exclusive; no orphan discount; operation fingerprint/idempotency; legacy partial fails closed |
| D3 deposit/mixed | Pre-session guard 20261025170000 + movements 20261025225255 + policy 20261025225913 + quote guard 20261026100000 | Reviewed as a coordinated unit, never guard alone; verified lounge-held deposit + cash balance reconcile; platform-held verification stays gated separately |
| D4 audit/refund/payout | Audit storage/logger real nine-argument contract; refund 20261027150000 + forward caller fix 20261031111003; payout 20261027180000 | Do not expose intermediate broken callers. Validate entire dependency set before enabling endpoints/clients; payout/refund lock ordering, negative linked reversals, commission, shift totals and immutable paid settlements |
| D5 Storage/Auth/Edge | Final proof path USER_ID/BOOKING_ID/receipt.EXT; private payment-proofs, pending/unpaid writes; canonical Mobile Edge source + Auth profile creation/account-disable contracts | Compose policies against existing policies (permissive policies OR together); deny other customer/staff upload; authorized signing only; preserve object bytes; public keys only in clients; runtime/JWT/revocation/failure recovery checks |
| C0 clients | Mobile 50cc1ce2 runtime + Dashboard 11d0c740 or a newly reviewed RC; backend-first compatibility window | Backend contract receipt checks pass before client use. Cached legacy Dashboard split checkout is not a safe fallback after canonical partial/mixed movements; require refreshed/minimum cashier client before writes |
| C1 activation | Exact tested backend/Edge/client SHAs, flags and reviewed rollout | Refund writes default OFF until canonical summary/receipts + actual authenticated journey accepted; transfer/platform refund UI stays unsupported; devices/store are separate gates |

The audit forward file currently embeds caller fixes as well as storage, so do not
move the whole historical file before its refund dependencies. A future baseline-
specific forward package must order storage/logger before caller replacement inside
the reviewed package, or keep refund writes inaccessible through the complete set.
No generic production SQL package can be certified without R1.

## Concrete recovery packet — prerequisites, not authorization

Owner's smallest external prerequisite: separately authorize supported full backup
acquisition with backup-capable credentials and an isolated restore test, OR supply
an independently acquired complete backup. Current task authorizes neither a hosted
connection nor backup configuration changes. Do not reuse the interrupted archive.

Prepare the following outside Git in owner/SYSTEM-only storage; no secrets in logs:

1. `inventory.json`: UTC capture window, source database/version, tool versions,
   filenames, sizes, SHA256, included/excluded schemas/data/roles/extensions,
   consistency mechanism, Storage object count/bytes and separately held config
   references. Define approved RPO/RTO with owner; do not invent time guarantees.
2. `integrity.log`: full custom-archive read (`pg_restore --file=NUL CANDIDATE` on
   Windows, not merely --list), exit status and checksum verification. Plain SQL
   needs full read + successful isolated restore; a digest alone proves no restore.
3. `restore-plan.md`: NEW disposable matching major-version DB/Supabase runtime,
   fresh storage directory/ports and no hosted callbacks/jobs/egress. Inventory
   managed roles/Auth/Storage schemas and extensions BEFORE choosing supported
   restore ordering/ownership/ACL handling. Never restore over an existing cluster,
   blindly replace Supabase-managed schemas or use --clean on an existing target.
4. `restore-result.json`: actual restore command/version/exit, isolated identity,
   errors, row counts per required table, constraints/ownership/grants/RLS,
   bookings/payments/movements/shift/payout totals and orphan checks. Store sensitive
   results privately; put only sanitized assertions in Git. Storage metadata needs
   separately restored bytes, checksum reconciliation and a private-read probe.
5. `recovery-decision.md`: measured recovery duration, approved data-loss window,
   off-device protected copy verified by checksum, owner sign-off, and exact
   maintenance/write-fence/restore/validation/reopen sequence. Restore-to-earlier-
   time after new payments loses writes: reconcile all intervening transactions;
   never silently roll back append-only money or paid settlements.

Official references: [migration history](https://supabase.com/docs/guides/deployment/database-migrations),
[backups and separate Storage coverage](https://supabase.com/docs/guides/platform/backups).
No backup was acquired, changed or restored here. Known candidate remains invalid.

## Compatibility/release packet and stop conditions

For EACH proposed forward delta, require: exact preimage hashes/signatures and
policy set; intended postimage; new unique version; prerequisite stage; transaction
and lock/statement budgets; preserved existing data; expected client impact; test
command/log; recovery procedure. Stop on drift, unexpected overload, permission
expansion, ledger discrepancy, restore failure or unsupported old-client behavior.

Rehearse ONLY reviewed missing deltas on a matching disposable baseline (not the
synthetic stack alone). Require partial/full/lost-ACK/concurrent checkout,
deposit+cash, refunds vs payout locks, shift close and financial reconciliation;
Auth revocation/RLS/direct DML and proof Storage/Edge contracts are separate gates.
Reuse unchanged suite logs; rerun changed dependency suites and the combined gate.
Actual two-client authenticated acceptance remains a later gate, not work here.

Only after evidence + new explicit rollout authorization: fence incompatible
cashier clients, recoverable backup checkpoint, reviewed backend dependency set,
canonical Edge/config, backend smoke/ledger check, protected Dashboard release,
real-identity signed Mobile, and staged feature activation/reconciliation. Keep
refund OFF until its full contract is accepted. Roll forward on incompatible money
state; never downgrade to split legacy collection or delete receipts/reversals.

Current result: source preflight implemented/tested; duplicate identities and new
live-read active-actor gap remain P1. Recovery + unknown effective baseline remain
P0 rollout blockers. Backend consolidation is **NOT complete**.
