import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
if(!directory||!report||(mode&&mode!=='--apply'))throw Error('Usage: live-read-fields.mjs PRIVATE REPORT [--apply]');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'));
const {Client}=require('pg');
const load=async name=>JSON.parse(await readFile(resolve(directory,name),'utf8'));
const s=await load('status.json'),f=await load('business-fixture.json'),u=new URL(s.DB_URL);
assert.equal(s.API_URL,'http://127.0.0.1:56821');assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const migration='20261101135552_live_booking_consumer_fields.sql',sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const preview=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const c=new Client({connectionString:s.DB_URL});await c.connect();const booking=randomUUID(),order=randomUUID();
const meta=async()=>(await c.query("SELECT p.oid::text,p.proowner::text,p.proacl::text,p.prosecdef,p.proconfig,pg_get_functiondef(p.oid) definition FROM pg_proc p WHERE oid='public.get_live_bookings_with_items(uuid)'::regprocedure")).rows[0];
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id,JSON.stringify({sub:id,role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const read=async()=>(await c.query('SELECT public.get_live_bookings_with_items($1) data',[f.lounge])).rows[0].data;
try{
 assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 await c.query('BEGIN');const before=await meta();
 await c.query(`INSERT INTO public.bookings(id,lounge_id,room_id,user_id,date,start_time,end_time,room_price,total_price,status,payment_status)
 VALUES($1,$2,$3,$4,'2099-01-16','10:00','11:00',10,10,'pending','unpaid')`,[booking,f.lounge,f.room,f.customer]);
 await actor(f.cashier);await c.query('SELECT public.start_booking_session($1)',[booking]);await c.query('RESET ROLE');
 await c.query("INSERT INTO public.canteen_orders(id,booking_id,lounge_id,user_id,items,total_price,status,note) VALUES($1,$2,$3,$4,'[]'::jsonb,0,'pending','LOCAL CONTRACT NOTE')",[order,booking,f.lounge,f.customer]);
 await actor(f.owner);const original=(await read()).find(row=>row.id===booking);assert.ok(original);
 await c.query('RESET ROLE');await c.query(preview);const after=await meta();
 const prefix=x=>x.definition.slice(0,x.definition.indexOf('  SELECT COALESCE(jsonb_agg('));assert.equal(prefix(after),prefix(before));
 const {definition:a,...ma}=after,{definition:b,...mb}=before;assert.deepEqual(ma,mb);
 await c.query(preview);assert.deepEqual(await meta(),after);
 await actor(f.owner);const row=(await read()).find(row=>row.id===booking);
 for(const [key,value] of Object.entries(original)){if(key!=='canteen_orders')assert.deepEqual(row[key],value,key);}
 const added=['date','scheduled_start_utc','scheduled_end_utc','payment_status','payment_method','is_open_time','checked_in_at','open_time_started_at','open_time_closed_at','open_time_pricing_snapshot'];
 for(const key of added)assert.ok(Object.hasOwn(row,key),key);
 assert.equal(row.date,'2099-01-16');assert.equal(row.payment_status,'unpaid');assert.equal(row.payment_method,'cash');
 assert.equal(row.is_open_time,false);assert.ok(!Number.isNaN(Date.parse(row.scheduled_start_utc)));assert.ok(!Number.isNaN(Date.parse(row.scheduled_end_utc)));assert.ok(!Number.isNaN(Date.parse(row.checked_in_at)));
 assert.equal(Date.parse(row.scheduled_start_utc),Date.UTC(2099,0,16,8));
 assert.equal(Date.parse(row.scheduled_end_utc),Date.UTC(2099,0,16,9));
 assert.equal(row.canteen_orders.find(item=>item.id===order).note,'LOCAL CONTRACT NOTE');
 await c.query('RESET ROLE');await c.query('SAVEPOINT overnight');
 await c.query("UPDATE public.bookings SET start_time='23:30',end_time='00:30' WHERE id=$1",[booking]);
 await actor(f.owner);const night=(await read()).find(item=>item.id===booking);
 assert.equal(Date.parse(night.scheduled_end_utc)-Date.parse(night.scheduled_start_utc),3600000);
 await c.query('ROLLBACK TO SAVEPOINT overnight');
 await c.query('RESET ROLE');await c.query('SAVEPOINT disabled');await c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[f.owner]);await actor(f.owner);
 await assert.rejects(read(),error=>error.code==='42501');await c.query('ROLLBACK TO SAVEPOINT disabled');
 await actor(f.customer);await assert.rejects(read(),error=>error.code==='42501');await c.query('ROLLBACK');
 assert.deepEqual(await meta(),before);
 if(mode==='--apply'){await c.query(sql);assert.deepEqual(await meta(),after);}
 await writeFile(report,JSON.stringify({environment:s.API_URL,migration,postgres:'17.11',addedFields:added,existingFieldsPreserved:true,canteenNote:true,scheduledUtcAndOvernightVerified:true,securityPrefixAndAclUnchanged:true,disabledOwnerDenied:true,customerDenied:true,idempotent:true,fixtureRolledBack:true,applied:mode==='--apply',releaseGate:'HOLD',evidence:'Local SQL role/claims contract, not browser acceptance'},null,2)+'\n');
 console.log('PASS live read: additive fields/types, legacy values, notes, unchanged security/ACL, two denials and idempotency; applied='+(mode==='--apply'));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Local field alignment failed:',e.code??'',e.message);process.exitCode=1;}finally{await c.end();}
