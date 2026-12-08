// Independent ledger assertions and real concurrent API settlement; synthetic only.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {createRequire} from 'node:module';
import {randomUUID,createHash} from 'node:crypto';
const [directory,report]=process.argv.slice(2),load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const s=await load('status.json'),f=await load('no-deposit-client-input.json'),state=await load('no-deposit-client-state.json'),accounts=await load('accounts.json');
assert.equal(s.API_URL,'http://127.0.0.1:56821');const u=new URL(s.DB_URL);assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME,'package.json')),{Client}=require('pg'),c=new Client({connectionString:s.DB_URL});await c.connect();
const tests=[];let stage='independent ledger';
async function reconciled(id){
 const b=(await c.query('SELECT status,payment_status,total_price,deposit_required,selected_activity_id,pricing_snapshot FROM public.bookings WHERE id=$1',[id])).rows[0];assert.equal(b.status,'completed');assert.equal(b.payment_status,'paid');assert.equal(Number(b.total_price),60);assert.equal(b.deposit_required,false);assert.equal(b.selected_activity_id,f.cards);assert.equal(b.pricing_snapshot.payment_after_play_allowed,true);assert.equal(Number(b.pricing_snapshot.base_rate),60);
 const payments=(await c.query('SELECT amount,commission,net_to_lounge FROM public.payments WHERE booking_id=$1',[id])).rows;assert.equal(payments.length,1);assert.equal(Number(payments[0].amount),60);assert.equal(Number(payments[0].commission),9);assert.equal(Number(payments[0].net_to_lounge),51);
 const movements=(await c.query('SELECT amount_minor,commission_minor,net_to_lounge_minor,shift_id,shift_payment_id,collection_purpose,payment_method FROM private.booking_money_movements WHERE booking_id=$1',[id])).rows;assert.equal(movements.length,1);const m=movements[0];assert.equal(Number(m.amount_minor),6000);assert.equal(Number(m.commission_minor),900);assert.equal(Number(m.net_to_lounge_minor),5100);assert.equal(m.shift_id,f.shift);assert.ok(m.shift_payment_id);assert.equal(m.collection_purpose,'settlement');assert.equal(m.payment_method,'manual_transfer');
 const shifts=(await c.query('SELECT amount,payment_method FROM public.shift_payments WHERE booking_id=$1 AND shift_id=$2',[id,f.shift])).rows;assert.equal(shifts.length,1);assert.equal(Number(shifts[0].amount),60);assert.equal(shifts[0].payment_method,'manual_transfer');
}
async function request(path,token,body){const r=await fetch(s.API_URL+path,{method:'POST',redirect:'error',headers:{apikey:s.ANON_KEY,Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(body),signal:AbortSignal.timeout(20000)});const b=await r.json();if(!r.ok)throw Object.assign(Error(b.message),{code:b.code});return b;}
try{
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');
 await reconciled(state.booking);tests.push('actual Mobile/Dashboard booking: agreement60, payment60, one movement60, one shift60, commission9/net51 after lost ACK');
 const tokens={};for(const role of ['customer','cashier']){const a=accounts.find(a=>a.persona===role);tokens[role]=(await request('/auth/v1/token?grant_type=password',s.ANON_KEY,{email:a.email,password:a.password})).access_token;}
 const rpc=(role,name,body)=>request('/rest/v1/rpc/'+name,tokens[role],body);
 stage='concurrent transfer';const day=(await c.query("SELECT to_char((now() AT TIME ZONE 'Africa/Cairo')::date+8,'YYYY-MM-DD') d")).rows[0].d;
 const hold=await rpc('customer','acquire_booking_hold',{p_room_ids:[f.room],p_start_at:day+'T12:00:00',p_end_at:day+'T13:00:00',p_hold_minutes:10});assert.equal(hold.success,true);
 const rooms=[{room_id:f.room,activity_id:f.cards,play_mode:'single',extra_controllers:0}];
 const quote=await rpc('customer','quote_my_booking_checkout',{p_hold_token:hold.hold_token,p_room_requests:rooms,p_extra_items:[]});assert.equal(quote.final_total,60);assert.equal(quote.payment_after_play_allowed,true);rooms[0].activity_quote_id=quote.activity_quote_id;
 const booking=await rpc('customer','create_my_booking_checkout',{p_hold_token:hold.hold_token,p_room_requests:rooms,p_extra_items:[],p_payment_method:'manual_transfer'}),id=booking.primary_booking_id;
 await rpc('cashier','start_booking_session',{p_booking_id:id});await rpc('cashier','complete_booking_session',{p_booking_id:id});
 const operations=[randomUUID(),randomUUID()];const settle=operation=>rpc('cashier','verify_booking_no_deposit_transfer',{p_booking_id:id,p_shift_id:f.shift,p_operation_id:operation,p_evidence_reference:'SYNTHETIC CONCURRENT TRANSFER ONLY',p_expected_amount_minor:6000});
 const race=await Promise.allSettled(operations.map(settle));assert.equal(race.filter(r=>r.status==='fulfilled').length,1);assert.equal(race.find(r=>r.status==='rejected').reason.code,'55000');tests.push('two simultaneous distinct settlement operations: one success, one55000, no double collection');
 const winner=race.find(r=>r.status==='fulfilled').value;assert.equal((await settle(winner.operation_id)).movement_id,winner.movement_id);tests.push('winning transfer receipt safely replays after concurrent request');
 await reconciled(id);tests.push('concurrent settlement independently reconciles one payment/movement/shift and commission');
 const migrations=[];for(const name of ['20261102162848_no_deposit_activity_settlement.sql','20261102170051_activity_booking_operational_fields.sql','20261102173103_booking_page_canonical_columns.sql']){const sql=await readFile(new URL('../../supabase/migrations/'+name,import.meta.url),'utf8');migrations.push({name,sha256:createHash('sha256').update(sql).digest('hex')});}
 await writeFile(report,JSON.stringify({environment:s.API_URL,tests,passed:tests.length,clientBooking:state.booking,concurrentBooking:id,migrations,evidence:'Actual local GoTrue/PostgREST plus independent PostgreSQL after actual Dart clients; synthetic rows preserved; not UI/hosted/bank acceptance'},null,2));console.log(tests.length+' independent client/concurrent-transfer groups passed');
}catch(e){console.error('Local transfer verification stopped at '+stage+': '+e.code+' '+e.message);process.exitCode=1;}finally{await c.end();}
