// Real installed local contract; all attempted writes below ROLLBACK. Does not
// perform a second committed collection on a browser-accepted paid booking.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
const [directory,bookingId,report]=process.argv.slice(2);
assert.match(bookingId??'',/^[0-9a-f-]{36}$/);assert.ok(report);
const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const s=await load('status.json'),a=await load('business-fixture.json'),b=await load('activity-client-input.json');
assert.equal(s.API_URL,'http://127.0.0.1:56821');const url=new URL(s.DB_URL);assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const {Client}=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'))('pg');
const c=new Client({connectionString:s.DB_URL});await c.connect();const tests=[];let baseline,finalState;
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify({...(id?{sub:id}:{}),role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const checkout=async(shift,operation=randomUUID(),amount=null)=>(await c.query('SELECT public.checkout_booking_cash_atomic($1::uuid,$2::uuid,$3::numeric,$4::uuid,0::numeric,0::numeric,NULL::text) receipt',[bookingId,shift,amount,operation])).rows[0].receipt;
async function state(){await c.query('RESET ROLE');return (await c.query(`SELECT jsonb_build_object(
 'booking',(SELECT to_jsonb(t) FROM public.bookings t WHERE id=$1),
 'payments',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY id),'[]') FROM public.payments t WHERE booking_id=$1),
 'movements',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY id),'[]') FROM private.booking_money_movements t WHERE booking_id=$1),
 'shift_entries',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY id),'[]') FROM public.shift_payments t WHERE booking_id=$1),
 'receipts',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY operation_id),'[]') FROM private.cash_collection_receipts t WHERE booking_id=$1)) data`,[bookingId])).rows[0].data;}
async function denied(name,id,shift,codes,prepare=async()=>{}){
 await c.query('RESET ROLE');await c.query('SAVEPOINT denied');let error;
 try{await prepare();await actor(id);try{await checkout(shift);}catch(e){error=e;}assert.ok(error,name);assert.ok(codes.includes(error.code),`${name}: ${error.code} ${error.message}`);}
 finally{await c.query('ROLLBACK TO SAVEPOINT denied');await c.query('RELEASE SAVEPOINT denied');}
 assert.deepEqual(await state(),baseline);tests.push({name,result:'PASS',code:error.code});
}
try{
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);
 await c.query('BEGIN');baseline=await state();
 assert.equal(baseline.booking.lounge_id,a.lounge);assert.equal(baseline.booking.payment_status,'unpaid');assert.equal(Number(baseline.booking.total_price),100);
 for(const key of ['payments','movements','shift_entries','receipts'])assert.equal(baseline[key].length,0);
 const shift=baseline.booking.shift_id,own=(await c.query('SELECT cashier_id,lounge_id,status FROM public.shifts WHERE id=$1',[shift])).rows[0];
 assert.equal(own.cashier_id,a.cashier);assert.equal(own.lounge_id,a.lounge);assert.equal(own.status,'open');tests.push({name:'existing synthetic booking unpaid and own open branch shift',result:'PASS'});
 const foreign=(await c.query("SELECT id FROM public.shifts WHERE lounge_id<>$1 AND status='open' ORDER BY id LIMIT 1",[a.lounge])).rows[0];assert.ok(foreign);
 const closed=(await c.query("SELECT id FROM public.shifts WHERE lounge_id=$1 AND status='closed' ORDER BY id LIMIT 1",[a.lounge])).rows[0];assert.ok(closed);
 await denied('no authenticated identity',null,shift,['28000']);
 await denied('customer cannot collect',a.customer,shift,['42501']);
 await denied('other branch cashier cannot collect',b.cashier,shift,['42501']);
 await denied('wrong branch shift rejected',a.cashier,foreign.id,['55000']);
 await denied('missing shift rejected',a.cashier,null,['22023']);
 await denied('unknown shift rejected',a.cashier,randomUUID(),['55000']);
 await denied('closed shift rejected',a.cashier,closed.id,['55000']);
 await denied('revoked cashier billing permission rejected',a.cashier,shift,['42501'],async()=>{await c.query("UPDATE public.staff_permissions SET is_enabled=false WHERE user_id=$1 AND lounge_id=$2 AND permission_key='billing_checkout'",[a.cashier,a.lounge]);});
 await actor(a.cashier);const operation=randomUUID(),receipt=await checkout(shift,operation);
 assert.equal(Number(receipt.collected_minor),10000);assert.equal(receipt.booking_id,bookingId);assert.equal(receipt.shift_id,shift);assert.equal(receipt.lounge_id,a.lounge);assert.equal(receipt.due_minor,0);
 const collected=await state();for(const key of ['payments','movements','shift_entries','receipts'])assert.equal(collected[key].length,1);
 assert.equal(Number(collected.payments[0].amount),100);assert.equal(Number(collected.movements[0].amount_minor),10000);assert.equal(Number(collected.movements[0].commission_minor),1500);assert.equal(Number(collected.shift_entries[0].amount),100);assert.equal(collected.receipts[0].actor_id,a.cashier);
 assert.equal(receipt.movement_id,collected.movements[0].id);assert.equal(receipt.shift_payment_id,collected.shift_entries[0].id);tests.push({name:'rollback-only canonical100 collection and ledger commission15 reconcile',result:'PASS'});
 await actor(a.cashier);const replay=await checkout(shift,operation);assert.equal(replay.replayed,true);assert.equal(replay.movement_id,receipt.movement_id);assert.deepEqual(await state(),collected);tests.push({name:'lost ACK same-operation replay has no new financial rows',result:'PASS'});
 await c.query('SAVEPOINT changed');await actor(a.cashier);let conflict;try{await checkout(shift,operation,5000);}catch(e){conflict=e;}assert.equal(conflict?.code,'22023');await c.query('ROLLBACK TO SAVEPOINT changed');assert.deepEqual(await state(),collected);tests.push({name:'same operation with changed amount denied atomically',result:'PASS'});
 await c.query('ROLLBACK');finalState=await state();assert.deepEqual(finalState,baseline);tests.push({name:'entire test rolled back; browser acceptance booking remains unpaid',result:'PASS'});
}catch(e){await c.query('ROLLBACK');throw e;}finally{await c.end();}
await writeFile(report,JSON.stringify({environment:s.API_URL,bookingId,mode:'ROLLBACK ONLY; NOT UI ACCEPTANCE',tests,passed:tests.length,bookingPreserved:true},null,2)+'\n',{flag:'wx'});
console.log(JSON.stringify({passed:tests.length,mode:'rollback only',bookingPreserved:true}));
