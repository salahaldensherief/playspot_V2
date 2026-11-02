import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID,createHash} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2),load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
assert.equal(mode,'--installed-local','Use only the reviewed installed local stack; this regression never applies migrations');
const s=await load('status.json'),f=await load('business-fixture.json'),u=new URL(s.DB_URL);assert.equal(s.API_URL,'http://127.0.0.1:56821');assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json')),{Client}=require('pg');const c=new Client({connectionString:s.DB_URL});await c.connect();
const migration='20261102162848_no_deposit_activity_settlement.sql',sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8'),cards=randomUUID(),tests=[];let stage='setup';
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify({...(id?{sub:id}:{}),role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const rpc=async(name,args,types)=>(await c.query(`SELECT to_jsonb(public.${name}(${args.map((_,i)=>'$'+(i+1)+(types?.[i]?'::'+types[i]:'')).join(',')})) r`,args)).rows[0].r;
async function denied(name,fn,code){await c.query('SAVEPOINT denied');let error;try{await fn()}catch(e){error=e}await c.query('ROLLBACK TO SAVEPOINT denied');assert.equal(error?.code,code,name+': '+error?.message);tests.push(name);}
try{
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');await c.query('BEGIN');
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1::uuid,'synthetic-no-deposit-'||$1::text,'Synthetic Cards','tabletop')",[cards]);
 await c.query('UPDATE public.lounges SET opening_time=NULL,closing_time=NULL,require_deposit_for_future=false,require_prepaid_first_time=false,allow_future_bookings=true,allow_request_without_shift=true WHERE id=$1',[f.lounge]);await c.query('UPDATE public.pricing_rules SET is_active=false WHERE lounge_id=$1',[f.lounge]);await c.query('UPDATE public.promotions SET is_active=false WHERE lounge_id=$1',[f.lounge]);
 await actor(f.cashier);const shift=await rpc('open_lounge_shift',[f.lounge,0,'SYNTHETIC NO DEPOSIT']);
 for(const method of ['cash','manual_transfer']){
  stage=method;const room=randomUUID();await c.query('RESET ROLE');if(method==='manual_transfer')await c.query('UPDATE public.lounges SET allow_cash_payment=false WHERE id=$1',[f.lounge]);await c.query("INSERT INTO public.rooms(id,lounge_id,name,hourly_rate_single,is_active,is_available,status,device_type) VALUES($1,$2,'SYNTHETIC NO DEPOSIT',100,true,true,'available','PS5')",[room,f.lounge]);await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2)',[room,cards]);
  await actor(f.owner);await rpc('configure_room_activity_rates',[room,'mixed',JSON.stringify([{activity_id:cards,enabled:true,hourly_rate_minor:6000}])],['uuid','text','jsonb']);
  await actor(f.customer);const date=(await c.query("SELECT to_char((now() AT TIME ZONE 'Africa/Cairo')::date+2,'YYYY-MM-DD') d")).rows[0].d;
  const hold=await rpc('acquire_booking_hold',[[room],date+'T12:00:00',date+'T13:00:00',10],['uuid[]','timestamp','timestamp','integer']);assert.equal(hold.success,true);
  const rooms=[{room_id:room,activity_id:cards,play_mode:'single',extra_controllers:0}],q=await rpc('quote_my_booking_checkout',[hold.hold_token,JSON.stringify(rooms),'[]',null],['uuid','jsonb','jsonb','text']);assert.equal(Number(q.final_total),60);assert.equal(q.reservation_deposit.required,false);assert.equal(Number(q.reservation_deposit.amount),0);tests.push(method+' authoritative quote60 with zero deposit');
  const types=['uuid','jsonb','jsonb','text','text','text','text'];
  if(method==='manual_transfer'){
   await c.query('RESET ROLE');await c.query('SAVEPOINT prepaid');await c.query('UPDATE public.lounges SET require_prepaid_first_time=true WHERE id=$1',[f.lounge]);await c.query('UPDATE public.profiles SET completed_bookings_count=0 WHERE id=$1',[f.customer]);await actor(f.customer);
   const prepaid=await rpc('quote_my_booking_checkout',[hold.hold_token,JSON.stringify(rooms),'[]',null],['uuid','jsonb','jsonb','text']);assert.equal(prepaid.payment_after_play_allowed,false);tests.push('first-visit prepayment policy cannot become no-deposit postpay');
   await denied('first-visit prepaid activity still requires transfer information',()=>rpc('create_my_booking_checkout',[hold.hold_token,JSON.stringify([{...rooms[0],activity_quote_id:prepaid.activity_quote_id}]),'[]',null,method,null,null],types),'22023');await c.query('ROLLBACK TO SAVEPOINT prepaid');await actor(f.customer);
   await denied('legacy PlayStation checkout retains sender requirement',()=>rpc('create_my_booking_checkout',[hold.hold_token,JSON.stringify([{room_id:room,play_mode:'single',extra_controllers:0}]),'[]',null,method,null,null],types),'22023');
  }
  rooms[0].activity_quote_id=q.activity_quote_id;const args=[hold.hold_token,JSON.stringify(rooms),'[]',null,method,null,null];const booking=await rpc('create_my_booking_checkout',args,types),id=booking.primary_booking_id;assert.ok(id);assert.equal((await rpc('create_my_booking_checkout',args,types)).primary_booking_id,id);tests.push(method+' no-deposit confirmation/retry without fabricated proof or collection');
  await c.query('RESET ROLE');assert.equal((await c.query('SELECT count(*) n FROM public.payments WHERE booking_id=$1',[id])).rows[0].n,'0');
  await actor(f.cashier);await denied(method+' fixed booking cannot bypass policy through Open Time conversion',()=>rpc('start_open_time_booking_session',[id]),'55000');
  const page=await rpc('get_lounge_bookings_page',[f.lounge,1,100],['uuid','integer','integer']);
  const entry=page.find(b=>b.data.id===id)?.data;assert.ok(entry);assert.equal(entry.deposit_required,false);assert.equal(entry.selected_activity_id,cards);assert.equal(entry.pricing_snapshot.payment_after_play_allowed,true);tests.push(method+' authorized operational page retains canonical activity and postpay fields');
  const start=await rpc('start_booking_session',[id]);assert.equal(start.status,'in_progress');assert.equal((await rpc('start_booking_session',[id])).idempotent,true);tests.push(method+' authorized no-deposit session starts and retries without payment');
  const operation=randomUUID(),settle=()=>rpc('verify_booking_no_deposit_transfer',[id,shift.id,operation,'SYNTHETIC ACTUAL TRANSFER ATTESTATION',6000],['uuid','uuid','uuid','text','bigint']);
  if(method==='manual_transfer')await denied('cannot attest final transfer before completion',settle,'55000');
  assert.equal((await rpc('complete_booking_session',[id,f.cashier])).payment_status,'unpaid');
  let receipt;
  if(method==='cash'){receipt=await rpc('checkout_booking_cash_atomic',[id,shift.id,null,operation],['uuid','uuid','bigint','uuid']);assert.equal((await rpc('checkout_booking_cash_atomic',[id,shift.id,null,operation],['uuid','uuid','bigint','uuid'])).movement_id,receipt.movement_id);}
  else{
   await actor(f.customer);await denied('customer cannot attest own transfer',settle,'42501');await actor(f.cashier);
   for(const [label,statement] of [['inactive cashier','UPDATE public.profiles SET is_active=false WHERE id=$1'],['Auth-banned cashier',"UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1"]]){
    await c.query('RESET ROLE');await c.query('SAVEPOINT inactive');await c.query(statement,[f.cashier]);await actor(f.cashier);await denied(label+' cannot settle transfer',settle,'42501');await c.query('ROLLBACK TO SAVEPOINT inactive');
   }
   await actor(f.owner);await rpc('set_staff_permission',[f.lounge,f.cashier,'billing_checkout',false]);await actor(f.cashier);await denied('revoked billing permission denies transfer settlement',settle,'42501');await actor(f.owner);await rpc('set_staff_permission',[f.lounge,f.cashier,'billing_checkout',true]);
   await c.query('RESET ROLE');await c.query('SAVEPOINT wrong_shift');await c.query('UPDATE public.shifts SET cashier_id=$1,staff_user_id=$1 WHERE id=$2',[f.owner,shift.id]);await actor(f.cashier);await denied('another cashier shift cannot receive transfer',settle,'55000');await c.query('ROLLBACK TO SAVEPOINT wrong_shift');await actor(f.cashier);
   await denied('client amount cannot underpay server total',()=>rpc('verify_booking_no_deposit_transfer',[id,shift.id,operation,'SYNTHETIC',5999],['uuid','uuid','uuid','text','bigint']),'22023');
   await denied('client amount cannot overpay server total',()=>rpc('verify_booking_no_deposit_transfer',[id,shift.id,operation,'SYNTHETIC',6001],['uuid','uuid','uuid','text','bigint']),'22023');
   await c.query('RESET ROLE');await c.query('SAVEPOINT failure_injection');await c.query("CREATE FUNCTION private.synthetic_transfer_failure() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'SYNTHETIC MOVEMENT FAILURE'; END $$; CREATE TRIGGER synthetic_transfer_failure BEFORE INSERT ON private.booking_money_movements FOR EACH ROW EXECUTE FUNCTION private.synthetic_transfer_failure()");await actor(f.cashier);await denied('late ledger failure rolls back entire transfer settlement',settle,'P0001');await c.query('RESET ROLE');
   for(const table of ['public.payments','public.shift_payments','private.booking_money_movements'])assert.equal((await c.query('SELECT count(*) n FROM '+table+' WHERE booking_id=$1',[id])).rows[0].n,'0');await c.query('ROLLBACK TO SAVEPOINT failure_injection');tests.push('failed transfer leaves no payment, shift entry or movement');await actor(f.cashier);
   receipt=await settle();assert.equal((await settle()).movement_id,receipt.movement_id);await denied('changed evidence cannot replay transfer receipt',()=>rpc('verify_booking_no_deposit_transfer',[id,shift.id,operation,'CHANGED',6000],['uuid','uuid','uuid','text','bigint']),'22023');
   await denied('new operation cannot collect same final transfer twice',()=>rpc('verify_booking_no_deposit_transfer',[id,shift.id,randomUUID(),'SYNTHETIC SECOND',6000],['uuid','uuid','uuid','text','bigint']),'55000');
  }
  assert.equal(Number(receipt.collected_minor),6000);tests.push(method+' final settlement/retry collects once after play');await c.query('RESET ROLE');
  const row=(await c.query(`SELECT b.total_price,b.pricing_snapshot,b.payment_status,b.is_open_time,
   (SELECT amount*100 FROM public.payments WHERE booking_id=b.id) paid,
   (SELECT commission*100 FROM public.payments WHERE booking_id=b.id) commission,
   (SELECT net_to_lounge*100 FROM public.payments WHERE booking_id=b.id) net,
   (SELECT sum(amount_minor) FROM private.booking_money_movements WHERE booking_id=b.id) movements,
   (SELECT sum(commission_minor) FROM private.booking_money_movements WHERE booking_id=b.id) movement_commission,
   (SELECT sum(amount)*100 FROM public.shift_payments WHERE booking_id=b.id) shift FROM public.bookings b WHERE id=$1`,[id])).rows[0];
  assert.equal(Number(row.total_price),60);assert.equal(Number(row.pricing_snapshot.base_rate),60);assert.equal(row.payment_status,'paid');assert.equal(row.is_open_time,false);for(const key of ['paid','movements','shift'])assert.equal(Number(row[key]),6000);assert.equal(Number(row.commission),900);assert.equal(Number(row.movement_commission),900);assert.equal(Number(row.net),5100);tests.push(method+' immutable agreement60, commission9, net51, payment/movement/shift equality');
  if(method==='manual_transfer'){
   await actor(f.owner);const refund=await rpc('initiate_booking_refund',[id,receipt.movement_id,1000,'SYNTHETIC RETURN',randomUUID(),true],['uuid','uuid','bigint','text','uuid','boolean']);await actor(f.cashier);const refundOp=randomUUID();const returned=await rpc('execute_booking_refund',[refund.refund_request_id,'manual_transfer','SYNTHETIC RETURN ATTESTATION',refundOp,shift.id],['uuid','text','text','uuid','uuid']);assert.equal(Number(returned.refunded_amount_minor),1000);assert.equal((await rpc('execute_booking_refund',[refund.refund_request_id,'manual_transfer','SYNTHETIC RETURN ATTESTATION',refundOp,shift.id],['uuid','text','text','uuid','uuid'])).refund_movement_id,returned.refund_movement_id);tests.push('no-deposit transfer remains compatible with canonical refund and replay');
   await c.query('RESET ROLE');const net=(await c.query(`SELECT
    (SELECT sum(amount_minor) FROM private.booking_money_movements WHERE booking_id=$1) movement,
    (SELECT sum(commission_minor) FROM private.booking_money_movements WHERE booking_id=$1) movement_commission,
    (SELECT amount*100 FROM public.payments WHERE booking_id=$1) payment,
    (SELECT commission*100 FROM public.payments WHERE booking_id=$1) commission,
    (SELECT sum(amount)*100 FROM public.shift_payments WHERE booking_id=$1) shift_in,
    (SELECT sum(e.amount)*100 FROM public.shift_expenses e JOIN private.booking_refund_requests r ON r.shift_expense_id=e.id WHERE r.booking_id=$1) shift_out`,[id])).rows[0];
   assert.equal(Number(net.movement),5000);assert.equal(Number(net.payment),5000);assert.equal(Number(net.commission),750);assert.equal(Number(net.movement_commission),750);
   assert.equal(Number(net.shift_in),6000);assert.equal(Number(net.shift_out),0);
   const reversal=(await c.query('SELECT shift_id,payment_method,amount_minor FROM private.booking_money_movements WHERE id=$1',[returned.refund_movement_id])).rows[0];assert.equal(reversal.shift_id,shift.id);assert.equal(reversal.payment_method,'manual_transfer');assert.equal(Number(reversal.amount_minor),-1000);tests.push('transfer refund nets50/commission7.50; shift gross60 plus electronic reversal10, no cash drawer expense');
  }
 }
 await c.query('ROLLBACK');
 await writeFile(report,JSON.stringify({environment:s.API_URL,tests,passed:tests.length,migration,sha256:createHash('sha256').update(sql).digest('hex'),appliedLocally:false,evidence:'Installed reviewed schema; regression writes rolled back, no migrations applied by this run; actual isolated PostgreSQL roles/ledgers, not UI/bank transfer'},null,2));console.log(tests.length+' no-deposit activity groups passed');
}catch(e){await c.query('ROLLBACK');console.error('No-deposit test stopped at '+stage+': '+e.code+' '+e.message);process.exitCode=1;}finally{await c.end();}
