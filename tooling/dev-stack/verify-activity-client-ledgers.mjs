// Read-only independent accounting assertions after the two actual Dart clients.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
const [directory,report]=process.argv.slice(2);
const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const status=await load('status.json'),input=await load('activity-client-input.json'),state=await load('activity-client-state.json');
assert.equal(status.API_URL,'http://127.0.0.1:56821');
const url=new URL(status.DB_URL);assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json')),{Client}=require('pg');
const c=new Client({connectionString:status.DB_URL});await c.connect();
try{
 await c.query('BEGIN READ ONLY');
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 const b=(await c.query('SELECT total_price,deposit_amount,status,payment_status,selected_activity_id,pricing_snapshot FROM public.bookings WHERE id=$1',[state.booking])).rows[0];
 assert.equal(Number(b.total_price),60);assert.equal(Number(b.deposit_amount),12);assert.equal(b.status,'completed');assert.equal(b.payment_status,'paid');assert.equal(b.selected_activity_id,input.cards);assert.equal(Number(b.pricing_snapshot.base_rate),60);
 const m=(await c.query('SELECT collection_purpose,payment_method,amount_minor,commission_minor,net_to_lounge_minor,shift_id,shift_payment_id FROM private.booking_money_movements WHERE booking_id=$1 ORDER BY amount_minor',[state.booking])).rows;
 assert.equal(m.length,2);assert.deepEqual(m.map(x=>Number(x.amount_minor)),[1200,4800]);assert.deepEqual(m.map(x=>x.payment_method),['manual_transfer','cash']);
 assert.equal(m[0].collection_purpose,'deposit');assert.ok(m.every(x=>x.shift_id===input.shift&&x.shift_payment_id));
 const gross=m.reduce((n,x)=>n+Number(x.amount_minor),0),commission=m.reduce((n,x)=>n+Number(x.commission_minor),0),net=m.reduce((n,x)=>n+Number(x.net_to_lounge_minor),0);
 assert.equal(gross,6000);assert.equal(gross,commission+net);
 const payments=(await c.query('SELECT amount,commission,net_to_lounge,payment_method FROM public.payments WHERE booking_id=$1',[state.booking])).rows;
 assert.equal(payments.length,1);const p=payments[0];assert.equal(Number(p.amount)*100,gross);assert.equal(Number(p.commission)*100,commission);assert.equal(Number(p.net_to_lounge)*100,net);assert.equal(p.payment_method,'mixed');
 const shifts=(await c.query('SELECT amount,payment_method FROM public.shift_payments WHERE booking_id=$1 AND shift_id=$2 ORDER BY amount',[state.booking,input.shift])).rows;
 assert.equal(shifts.length,2);assert.deepEqual(shifts.map(x=>Number(x.amount)*100),[1200,4800]);
 const rate=(await c.query('SELECT hourly_rate_minor FROM private.room_activity_rates WHERE room_id=$1 AND activity_id=$2',[input.room,input.cards])).rows[0];assert.equal(Number(rate.hourly_rate_minor),8000);
 assert.equal(Number((await c.query('SELECT count(*) n FROM public.bookings WHERE room_id=$1',[input.room])).rows[0].n),1);
 await c.query('COMMIT');
 await writeFile(report,JSON.stringify({environment:status.API_URL,booking:state.booking,agreedRate:60,currentRate:80,grossMinor:gross,commissionMinor:commission,netToLoungeMinor:net,movements:2,paymentRows:1,shiftEntries:2,verifiedSyntheticDepositMinor:1200,cashMinor:4800,duplicateBookings:0,evidence:'Independent read-only PostgreSQL after real Mobile and Dashboard Auth/data-source requests; no external money, hosted compatibility or interactive UI claim'},null,2));
 console.log('Independent activity booking/payment/movement/commission/shift reconciliation passed.');
}finally{await c.end();}
