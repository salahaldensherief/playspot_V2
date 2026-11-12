// Synthetic DB acceptance, not browser/UI or hosted compatibility evidence.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { writeFileSync } from 'node:fs';
const name = process.argv[2];
assert.match(name ?? '', /^playspot-rc-cycle-20261112-[123]$/);
const workflow = process.argv[3] === 'workflow';
function sql(query) {
  return execFileSync('wsl', ['-d', 'PlaySpotAcceptance20261030', '--', 'docker',
    '-H', 'unix:///run/playspot-docker.sock', 'exec', '-i', name,
    'psql', '-X', '-qAt', '-h', '/tmp', '-U', 'supabase_admin', '-d', 'postgres',
    '-v', 'ON_ERROR_STOP=1'], { input: query, encoding: 'utf8' }).trim();
}
const integrity = `
DO $$ DECLARE fk record; joins text; present text; missing bigint;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') THEN RAISE EXCEPTION 'sentinel'; END IF;
 IF EXISTS(SELECT 1 FROM pg_constraint WHERE contype='f' AND NOT convalidated) THEN RAISE EXCEPTION 'unvalidated FK'; END IF;
 IF EXISTS(SELECT 1 FROM pg_trigger WHERE NOT tgisinternal AND tgenabled <> 'O') THEN RAISE EXCEPTION 'disabled trigger'; END IF;
 FOR fk IN SELECT * FROM pg_constraint WHERE contype='f' LOOP
   SELECT string_agg(format('s.%I=d.%I',a.attname,b.attname),' AND '), string_agg(format('s.%I IS NOT NULL',a.attname),' AND ')
   INTO joins,present FROM unnest(fk.conkey,fk.confkey) k(src,dst)
   JOIN pg_attribute a ON a.attrelid=fk.conrelid AND a.attnum=k.src
   JOIN pg_attribute b ON b.attrelid=fk.confrelid AND b.attnum=k.dst;
   EXECUTE format('SELECT count(*) FROM %s s WHERE %s AND NOT EXISTS(SELECT 1 FROM %s d WHERE %s)', fk.conrelid::regclass,present,fk.confrelid::regclass,joins) INTO missing;
   IF missing <> 0 THEN RAISE EXCEPTION 'Orphans: % %',fk.conname,missing; END IF;
 END LOOP;
 IF EXISTS(SELECT 1 FROM private.booking_money_movements m JOIN public.shift_payments s ON s.id=m.shift_payment_id WHERE m.movement_type='collection' AND round(s.amount*100)::bigint<>m.amount_minor) THEN RAISE EXCEPTION 'shift movement mismatch'; END IF;
 IF EXISTS(SELECT p.id FROM public.payments p JOIN private.booking_money_movements m ON m.payment_id=p.id GROUP BY p.id,p.amount HAVING round(p.amount*100)::bigint<>sum(m.amount_minor)) THEN RAISE EXCEPTION 'payment movement mismatch'; END IF;
 IF EXISTS(SELECT 1 FROM public.rooms r WHERE r.status='occupied' AND NOT EXISTS(SELECT 1 FROM public.bookings b WHERE b.room_id=r.id AND b.status='in_progress')) THEN RAISE EXCEPTION 'occupied without session'; END IF;
END $$;
SELECT json_build_object('fkCount',(SELECT count(*) FROM pg_constraint WHERE contype='f'),'bookings',(SELECT count(*) FROM public.bookings),'auditRows',(SELECT count(*) FROM public.room_status_audit),'movements',(SELECT count(*) FROM private.booking_money_movements),'payments',(SELECT count(*) FROM public.payments),'shiftPayments',(SELECT count(*) FROM public.shift_payments));`;
const before = JSON.parse(sql(integrity));
const booking = 'e1000000-0000-4000-8000-000000000004';
const snapshot = sql(`SELECT pricing_snapshot::text FROM public.bookings WHERE id='${booking}';`);
let receipt;
if (workflow) {
  const operation = randomUUID();
  const actor = `SET LOCAL ROLE authenticated; SELECT set_config('request.jwt.claim.sub','a1230033-bb32-4197-bd49-257b47b37df8',true); SELECT set_config('request.jwt.claims','{"sub":"a1230033-bb32-4197-bd49-257b47b37df8","role":"authenticated"}',true);`;
  const call = `public.checkout_booking_cash_atomic(p_booking_id=>'${booking}',p_shift_id=>'d1000000-0000-4000-8000-000000000001',p_amount_minor=>NULL,p_operation_id=>'${operation}')`;
  const output = sql(`BEGIN; ${actor} SELECT ${call}; SELECT ${call}; COMMIT;`).split('\n');
  const receipts = output.filter(line=>line.startsWith('{') && line.includes('movement_id')).map(JSON.parse);
  assert.equal(receipts.length,2);
  assert.equal(receipts[0].collected_minor,9000);
  assert.equal(receipts[1].replayed,true);
  assert.equal(receipts[0].movement_id,receipts[1].movement_id);
  receipt = {collectedMinor:9000,replayVerified:true};
  const totals=JSON.parse(sql(`SELECT json_build_object('movements',(SELECT count(*) FROM private.booking_money_movements WHERE booking_id='${booking}'),'shiftRows',(SELECT count(*) FROM public.shift_payments WHERE booking_id='${booking}'),'minor',(SELECT sum(amount_minor) FROM private.booking_money_movements WHERE booking_id='${booking}'));`));
  assert.deepEqual(totals,{movements:1,shiftRows:1,minor:9000});
  assert.equal(sql(`SELECT pricing_snapshot::text FROM public.bookings WHERE id='${booking}';`),snapshot);
}
const after=JSON.parse(sql(integrity));
const report={name,network:'none',hostPorts:[],workflow,before,after,receipt,integrityPassed:true};
writeFileSync(`D:/PlaySpotReleaseDelivery/20261112/${name}.json`,JSON.stringify(report,null,2));
console.log(JSON.stringify(report));
