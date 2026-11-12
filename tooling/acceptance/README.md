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
