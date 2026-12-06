// Isolated synthetic environment only. Never initialize or reset a hosted project.
import{readFile,writeFile}from'node:fs/promises';
import{createRequire}from'node:module';
import assert from'node:assert/strict';
const{Client}=createRequire(process.env.PLAYSPOT_TEST_RUNTIME+'/package.json')('pg');
const p=process.env.PLAYSPOT_PRIVATE_DIR+'/';

assert.ok(process.env.PLAYSPOT_PRIVATE_DIR, 'Provide the protected isolated private directory');
const s=JSON.parse(await readFile(p+'status.json','utf8')),f=JSON.parse(await readFile(p+'lab-fixture.json','utf8'));
const u=new URL(s.DB_URL);
assert.equal(u.hostname,'127.0.0.1');
assert.equal(u.port,'56822');
const c=new Client({connectionString:s.DB_URL});
await c.connect();
const ids=[f.ids.booking1ActiveFixed,f.ids.booking2ActiveOpenTime];

try{assert.equal((await c.query("select count(*)::int n from private.local_development_environment where environment='synthetic-only-v1'")).rows[0].n,1);
await c.query('BEGIN');
const original=(await c.query('select * from bookings where id=ANY($1::uuid[]) for update',[ids])).rows;
assert.equal(original.length,2);
// Imported Lab rows had an empty canonical pricing snapshot. Once corrected,
// retain the existing agreed schedule/snapshot; elapsed/overtime is intentional.
if (original.some(row => Object.keys(row.pricing_snapshot ?? {}).length > 0)) {
  await c.query('ROLLBACK');
  console.log('Existing canonical snapshot retained; no fixture rewrite performed');
  process.exitCode=0;
  await c.end();
  process.exit(0);
}

const omit=['date','start_time','end_time','open_time_started_at','actual_start_time','updated_at','start_at','end_at','booking_period','cashier_capacity_period','pricing_snapshot'];
const stable=rows=>rows.map(r=>Object.fromEntries(Object.entries(r).filter(([k])=>!omit.includes(k)).map(([k,v])=>[k, typeof v==='string' && /^-?\d+(\.\d+)?$/.test(v)?Number(v):v])));
await writeFile(process.env.PLAYSPOT_EVIDENCE_DIR+'/fixture-before.json',JSON.stringify(original,null,2));
const ledgers=async()=>(await c.query("select (select md5(string_agg(row_to_json(x)::text,'' order by row_to_json(x)::text)) from payments x) p,(select md5(string_agg(row_to_json(x)::text,'' order by row_to_json(x)::text)) from shift_payments x) s,(select md5(string_agg(row_to_json(x)::text,'' order by row_to_json(x)::text)) from private.booking_money_movements x) m")).rows;
const ledgerBefore=await ledgers();
await c.query(`UPDATE bookings SET date=(now() AT TIME ZONE 'Africa/Cairo')::date, start_time=((now()-interval '15 minutes') AT TIME ZONE 'Africa/Cairo')::time,end_time=((now()+interval '45 minutes') AT TIME ZONE 'Africa/Cairo')::time WHERE id=$1 AND lounge_id=$2 AND status='in_progress' AND is_open_time=false`,[ids[0],f.ids.branchA]);
await c.query(`UPDATE bookings SET date=((now()-interval '30 minutes') AT TIME ZONE 'Africa/Cairo')::date,start_time=((now()-interval '30 minutes') AT TIME ZONE 'Africa/Cairo')::time,end_time=((now()+interval '150 minutes') AT TIME ZONE 'Africa/Cairo')::time,open_time_started_at=now()-interval '30 minutes' WHERE id=$1 AND lounge_id=$2 AND status='in_progress' AND is_open_time=true`,[ids[1],f.ids.branchA]);
const after=(await c.query('select * from bookings where id=ANY($1::uuid[]) order by id',[ids])).rows;
for(const old of original){if(Object.keys(old.pricing_snapshot??{}).length)assert.deepEqual(after.find(x=>x.id===old.id).pricing_snapshot,old.pricing_snapshot);
}
assert.deepEqual(stable(after),stable(original.sort((a,b)=>a.id.localeCompare(b.id))));
assert.deepEqual(await ledgers(),ledgerBefore);
await c.query('COMMIT');
console.log('Synthetic timing refreshed with financial invariants preserved');
}catch(e){await c.query('ROLLBACK');
throw e;
}finally{await c.end();
}
