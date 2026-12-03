// Existing synthetic browser-created booking only; never creates bookings/funds.
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import assert from 'node:assert/strict';
const [directory,bookingId,report]=process.argv.slice(2);
assert.match(bookingId??'',/^[0-9a-f-]{36}$/);
const load=async name=>JSON.parse(await readFile(resolve(directory,name),'utf8'));
const config=await load('status.json'),accounts=await load('accounts.json');
const base='http://127.0.0.1:56821';assert.equal(config.API_URL,base);
const dbUrl=new URL(config.DB_URL);assert.equal(dbUrl.hostname,'127.0.0.1');assert.equal(dbUrl.port,'56822');
const {Client}=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'))('pg');
const db=new Client({connectionString:config.DB_URL});await db.connect();
const checks=[];
async function request(path,token,body,{method='POST',raw=false}={}){
 return fetch(base+path,{method,redirect:'error',signal:AbortSignal.timeout(15000),
   headers:{apikey:config.ANON_KEY,...(token?{Authorization:`Bearer ${token}`}:{ }),
     'Content-Type':raw?'image/png':'application/json',...(raw?{'x-upsert':'true'}:{})},
   body:body===undefined?undefined:raw?body:JSON.stringify(body)});
}
async function auth(persona){
 const account=accounts.find(a=>a.persona===persona);assert.ok(account);
 const result=await request('/auth/v1/token?grant_type=password',null,{email:account.email,password:account.password});
 assert.equal(result.status,200,'Existing synthetic login failed');return (await result.json()).access_token;
}
async function snapshot(){return (await db.query(`SELECT b.id,b.user_id,b.status,b.payment_status,b.total_price,b.deposit_amount,b.receipt_url,
 (SELECT count(*)::int FROM public.payments p WHERE p.booking_id=b.id) payments,
 (SELECT count(*)::int FROM private.booking_money_movements m WHERE m.booking_id=b.id) movements,
 (SELECT count(*)::int FROM public.shift_payments s WHERE s.booking_id=b.id) shift_entries,
 (SELECT count(*)::int FROM public.bookings x WHERE x.room_id=b.room_id AND x.user_id=b.user_id AND x.date=b.date AND x.start_time=b.start_time AND x.end_time=b.end_time) same_slot_bookings
 FROM public.bookings b WHERE b.id=$1`,[bookingId])).rows[0];}
try{
 assert.equal((await db.query("SELECT count(*)::int n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,1);
 const before=await snapshot();assert.ok(before?.receipt_url,'Browser attachment must already exist');
 const customer=accounts.find(a=>a.persona==='customer');assert.equal(before.user_id,customer.id);
 assert.equal(before.payment_status,'unpaid');assert.equal(before.movements,0);assert.equal(before.shift_entries,0);assert.equal(before.same_slot_bookings,1);
 checks.push('existing browser-created booking only; one request, unpaid, zero financial movements');
 const bucket=(await db.query("SELECT public FROM storage.buckets WHERE id='payment-proofs'")).rows[0];assert.equal(bucket.public,false);
 checks.push('proof bucket remains private');
 const token=await auth('customer');
 const download=await request('/storage/v1/object/authenticated/payment-proofs/'+before.receipt_url,token,undefined,{method:'GET'});
 assert.equal(download.status,200);const bytes=Buffer.from(await download.arrayBuffer());assert.ok(bytes.length>0);
 checks.push('real authenticated Storage download returns attached image');
 const publicRead=await request('/storage/v1/object/public/payment-proofs/'+before.receipt_url,null,undefined,{method:'GET'});assert.ok(publicRead.status>=400);await publicRead.arrayBuffer();
 checks.push('anonymous public proof download denied');
 const cashier=await auth('cashier');
 const write=await request('/storage/v1/object/payment-proofs/'+before.receipt_url,cashier,bytes,{raw:true});assert.ok(write.status>=400);await write.arrayBuffer();
 checks.push('cashier cannot overwrite customer proof');
 const wrong=await request('/rest/v1/rpc/attach_my_booking_receipt',token,{p_booking_id:bookingId,p_receipt_url:customer.id+'/00000000-0000-0000-0000-000000000000/receipt.png'});assert.equal(wrong.status,403);await wrong.arrayBuffer();
 checks.push('cross-booking object path association denied');
 for(let i=0;i<2;i++){
  const replay=await request('/rest/v1/rpc/attach_my_booking_receipt',token,{p_booking_id:bookingId,p_receipt_url:before.receipt_url});assert.equal(replay.status,200);
  const body=await replay.json();assert.equal(body.success,true);assert.equal(body.booking_id,bookingId);assert.equal(body.receipt_url,before.receipt_url);
 }
 checks.push('canonical association replay/lost ACK confirms same booking/path');
 const after=await snapshot();assert.deepEqual(after,before);
 checks.push('booking/receipt/payment/movement/shift totals unchanged after denied writes and retries');
 await writeFile(report,JSON.stringify({environment:base,bookingId,checks,financial:after,evidence:'Real browser attachment prerequisite + local Auth/Storage/PostgREST and independent PostgreSQL; synthetic image, no external money'},null,2)+'\n',{flag:'wx'});
 console.log(checks.length+' focused local receipt recovery/authorization/accounting groups passed');
}finally{await db.end();}
