# Local Lab recovery — 12 November 2026

Never run the retired `seed-lab-scenarios.mjs`. It disabled referential and
append-only triggers while deleting interconnected bookings/shifts. Its source
is preserved, but its entry point now fails before any I/O.

## Safe database fixture replacement

Run in the existing verified WSL distribution, against its dedicated daemon:

```powershell
wsl -d PlaySpotAcceptance20261030 -- sh /mnt/d/PlaySpotWork/integration-20261111/mobile/tooling/acceptance/restore-fresh-lab.sh playspot-rc-cycle-20261112-review clean
```

The name must be NEW. Existing names are rejected. This creates a new volume,
networkless PostgreSQL 17.11 container, restores roles without passwords and the
checksum-pinned baseline using `--single-transaction --exit-on-error`. It never
deletes an old runtime, edits its data, changes a client's backend or initializes
Docker. No ports are published. Old evidence/audit/financial history stays intact.
The only role bootstrap adaptation skips `CREATE ROLE supabase_admin`, because
initdb already created that identical canonical superuser; role ALTERs, grants,
grantors and ADMIN OPTION are retained. Local Unix socket trust is contained in
the networkless container; host connections are rejected.

Runtime storage: new `<runtime>-data` volume under the dedicated
`/var/lib/playspot-docker`, inside `D:/PlaySpotIsolated20261030/wsl`.
Containers/volumes are retained, not pruned. After a daemon restart, explicitly
start the intended existing container and its postgres process; never rerun restore
over it. Service startup/relays require a persistent process/session.

This is DATABASE fixture replacement, not a full Supabase reset. Auth/API/Storage
binding and full browser acceptance of a fresh replacement remain separate gates.
Do not point applications at these networkless databases or call them working E2E.

## Provenance and verification

The untouched `source-local-full.dump` is NOT restorable: single-transaction restore
fails `room_status_audit_booking_id_fkey` for a deleted booking. It remains unchanged.
Antigravity's clean baseline is a DERIVED synthetic fixture: it reconstructed
three missing historical bookings from audit/notification information and supplied
synthetic prices/snapshots. This is not recovery of the original agreed records or
an approved repair technique for real customer data. All 35 audit rows were retained.

Private baseline directory:
`/opt/playspot-lab-p1-20261112/private` in PlaySpotAcceptance20261030.
Original SHA256 `5250caeb05999c1f74f0217e658126032a16b2d0d06be7a9d90ec2acebfcbc60`.
Derived baseline SHA256 `ec8cc4ef8935ba643b15a65ab5a9ceed6ebe28a2daa2e2514d73b8b500e41665`.
No dumps, accounts, tokens or generated client configuration belong in Git.

`verify-fresh-lab.mjs <runtime> workflow` independently scans all 256 FKs,
constraint validation and enabled triggers, reconciles payment/movement/shift
amounts, collects synthetic booking 4 with the authenticated cashier database role,
replays the same operation and checks one receipt movement and immutable snapshot.
It simulates the authenticated DB context; it is not GoTrue/UI login.
Names 1/2/3 are intentionally allowlisted for the recorded verification.
Two restore→workflow→fresh replacement cycles passed; the third is clean.

`verify-lab-workflows.mjs` uses real local Auth/PostgREST for all five synthetic
personas. Set `PLAYSPOT_PRIVATE_DIR` and `PLAYSPOT_EVIDENCE_DIR` explicitly. It accepts
only the reviewed loopback APIs 56821/56921, never resets afterward and preserves
the resulting evidence. Baseline workflows are single-use; do not rerun against
already collected fixtures. `verify-restored-contracts.mjs` is repeatable and
read-only except ordinary local login sessions.

Evidence: `D:/PlaySpotReleaseDelivery/20261112`. These results do not verify any
hosted compatibility, Production recovery or external financial transfer.

## Full Supabase recovery and current frozen clients (13 November)

The DATABASE-only limitation above is superseded only for the two NEW full-service
projects `playspot-full-rc-20261112-1` and `-2`. Each independently restored the
checksum-pinned DERIVED synthetic archive and passed real Auth/API/Storage/Realtime
acceptance. The original damaged archive still fails; no claim of real-data recovery.
See `docs/audits/FINAL_LOCAL_INTEGRATION_20261113.md` for exact source/evidence/limits.

`create-full-stack.sh 1` / `2` was used in the verified WSL distribution. It requires
the exact dedicated daemon/root, pinned CLI2.122.0 and NEW directories/resources.
The two recorded names now exist and MUST NOT be rerun/reset. It rejects reuse,
saves the fresh managed DB, restores managed schemas into ONLY its new empty DB,
then applies the two reviewed publication/policy compatibility migrations before
Auth/REST/Storage/Realtime start. It does not replay the migration directory.

Existing runtime resume (not replacement): first verify registry BasePath remains
`D:\PlaySpotIsolated20261030\wsl`, daemon ID
`a5425fa1-5622-4997-8e86-a80a06cec53d`, root `/var/lib/playspot-docker`.
If that exact daemon is stopped, run the existing `/opt/playspot-acceptance/daemon.sh`
in this WSL distribution in a persistent hidden Windows process. Do not use Docker
Desktop or a different context/root as fallback. Existing containers have restart
policies; inspect them before starting anything. Resume the two existing relays:

```powershell
wsl -d PlaySpotAcceptance20261030 --exec python3 /opt/playspot-full-rc-20261112-1/loopback_relay.py
wsl -d PlaySpotAcceptance20261030 --exec python3 /opt/playspot-full-rc-20261112-2/loopback_relay.py
```

Each relay is a foreground process; keep its owned session alive (or use
`Start-Process -WindowStyle Hidden` with separate local log files). Do not run twice
on occupied ports. Check actual `ss -lnt`127.0.0.1 bindings57021..24/57121..24 and
internal-only Docker networks before accepting clients. Never prune/delete storage.
To pause, stop ONLY the exact owned relay/Web PIDs after checking command lines;
container stop is limited to the nine exact project-suffixed container names.
Do not stop the shared dedicated daemon or run CLI `stop --no-backup`, down/reset,
volume removal or restore against an existing project. Old Labs stay preserved.

Private account/config/fixture files are in `/opt/<project>/private`; never print,
commit or move service keys into Flutter. Five synthetic personas retain the same
restored identities. Default server-auth/verified-phone behavior stays enabled.

Current frozen Web roots and API:

- Mobile `D:/PlaySpotReleaseDelivery/20261112/full-stack/mobile-d1816404/build/web`.
- Dashboard `D:/PlaySpotReleaseDelivery/20261112/full-stack/dashboard-5b388687/build/web`.
- Both API `http://127.0.0.1:57121`; private generated public config outside Git.
- Existing `serve-final-rc.mjs` in that evidence directory binds only localhost,
  explicit ports51881/51882 and CSP57121. Pass frozen Web root and port; no fixture
  entry point or hosted fallback. Verify served JS SHA256 against frozen manifest.

Read-only repeatable integrity verification:
`node tooling/acceptance/verify-full-stack-state.mjs` (also performs ordinary local
login to exercise branch denials), writes a NEW timestamped evidence file.
`open-time-policy.test.mjs` uses rollback-only synthetic authorization cases on
both stacks. Never run tests on an inferred/hosted target.

The API workflow and full-service Dart probe mutate synthetic data and preserve
their results; do not rerun successful single-use booking/payment fixtures blindly.
Explicit probe variables: `PLAYSPOT_FULL_STACK_PRIVATE` points to the selected
local private directory; optional `PLAYSPOT_RECOVERY_SLOT_HOURS` selects fresh
future fixture time. Full probe:
`flutter test --no-pub test/local/full_service_recovery_test.dart`.
`prepare-open-time-ui.mjs` was already used to enable the policy through the
authorized synthetic OWNER; do not repeat as an implicit policy reset.

New full-service probes are API/client evidence, not completion of the remaining
same-booking interactive customer→cashier journey. Browser capability was removed
mid-acceptance; follow the bounded manual procedure in the final report until the
approved capability returns. Visual approval, Android and Production remain gated.
