// Scoped canonical deposit/session/settlement and activity discovery integration.
// Synthetic fixtures are rollback-only. Optional apply commits only the reviewed SQL.
import assert from 'node:assert/strict';import {readFile,writeFile} from 'node:fs/promises';import {createRequire} from 'node:module';import {resolve} from 'node:path';import {randomUUID,createHash} from 'node:crypto';
const [directory,report,flag]=process.argv.slice(2);const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));const status=await load('status.json'),f=await load('business-fixture.json');const url=new URL(status.DB_URL);assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json')),{Client}=require('pg');const c=new Client({connectionString:status.DB_URL});await c.connect();
const names=['20261101231853_activity_discovery_starting_rates.sql','20261101231957_verified_activity_deposit_session.sql'];const migrations=[];for(const name of names){const sql=await readFile(new URL('../../supabase/migrations/'+name,import.meta.url),'utf8');migrations.push({name,sql,sha256:createHash('sha256').update(sql).digest('hex')});}
const tests=[];let stage='setup';const room=randomUUID(),cards=randomUUID();
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id,JSON.stringify({sub:id,role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const rpc=async(name,args,types)=>(await c.query(`SELECT to_jsonb(public.${name}(${args.map((_,i)=>'$'+(i+1)+(types?.[i]?'::'+types[i]:'')).join(',')})) result`,args)).rows[0].result;
async function denied(name,action,code){await c.query('SAVEPOINT denied');let e;try{await action()}catch(error){e=error}await c.query('ROLLBACK TO SAVEPOINT denied');assert.ok(e,name);assert.equal(e.code,code,name+': '+e.message);tests.push(name);}
try{
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);await c.query('BEGIN');
 if(flag!=='--installed-local')for(const m of migrations)await c.query(m.sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,''));
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1::uuid,'synthetic-cards-'||$1::text,'Synthetic cards','tabletop')",[cards]);
 await c.query("INSERT INTO public.rooms(id,lounge_id,name,hourly_rate_single,hourly_rate_multi,is_active,is_available,status,device_type) VALUES($1,$2,'SYNTHETIC ACTIVITY FINANCE',100,120,true,true,'available','PS5')",[room,f.lounge]);await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2)',[room,cards]);
 await c.query('UPDATE public.lounges SET opening_time=NULL,closing_time=NULL,require_deposit_for_future=true,future_deposit_percentage=20,allow_future_bookings=true,allow_request_without_shift=true WHERE id=$1',[f.lounge]);await c.query('UPDATE public.promotions SET is_active=false WHERE lounge_id=$1',[f.lounge]);await c.query('UPDATE public.pricing_rules SET is_active=false WHERE lounge_id=$1',[f.lounge]);
 await actor(f.owner);await rpc('configure_room_activity_rates',[room,'mixed',JSON.stringify([{activity_id:cards,enabled:true,hourly_rate_minor:6000}])],['uuid','text','jsonb']);
 stage='discovery';await actor(f.customer);let discovered=await rpc('discover_lounges',[null,null,null,null,[cards],'nearest',false,20,0],['numeric','numeric','text','text','uuid[]','text','boolean','integer','integer']);assert.equal(discovered.length,1);assert.equal(discovered[0].id,f.lounge);assert.equal(Number(discovered[0].price_per_hour),60);tests.push('filtered discovery advertises eligible activity rate 60, not room base 100');
 discovered=await rpc('discover_lounges',[null,null,null,'synthetic-cards-'+cards,null,'nearest',false,20,0],['numeric','numeric','text','text','uuid[]','text','boolean','integer','integer']);assert.equal(Number(discovered[0].price_per_hour),60);tests.push('activity/game text search advertises matching room rate');
 await c.query('RESET ROLE');await c.query('SAVEPOINT disabled');await c.query('UPDATE private.room_activity_rates SET enabled=false WHERE room_id=$1',[room]);await actor(f.customer);discovered=await rpc('discover_lounges',[null,null,null,null,[cards],'nearest',false,20,0],['numeric','numeric','text','text','uuid[]','text','boolean','integer','integer']);assert.equal(discovered.length,0);await c.query('ROLLBACK TO SAVEPOINT disabled');tests.push('disabled activity cannot advertise a matching lounge');
 stage='quote/create';await actor(f.cashier);const shift=await rpc('open_lounge_shift',[f.lounge,0,'SYNTHETIC ACTIVITY FINANCE']);await actor(f.customer);
 const date=(await c.query("SELECT to_char((now() AT TIME ZONE 'Africa/Cairo')::date+2,'YYYY-MM-DD') d")).rows[0].d;
 const hold=await rpc('acquire_booking_hold',[[room],date+'T12:00:00',date+'T13:00:00',10],['uuid[]','timestamp','timestamp','integer']);assert.equal(hold.success,true);
 const rooms=[{room_id:room,activity_id:cards,play_mode:'single',extra_controllers:0}];const q=await rpc('quote_my_booking_checkout',[hold.hold_token,JSON.stringify(rooms),'[]',null],['uuid','jsonb','jsonb','text']);assert.equal(Number(q.final_total),60);assert.equal(Number(q.reservation_deposit.amount),12);rooms[0].activity_quote_id=q.activity_quote_id;
 const checkout=[hold.hold_token,JSON.stringify(rooms),'[]',null,'cash',null,null],types=['uuid','jsonb','jsonb','text','text','text','text'];
 await denied('required activity deposit cannot be bypassed with cash',()=>rpc('create_my_booking_checkout',checkout,types),'23514');checkout[4]='manual_transfer';checkout[5]='01000000000';checkout[6]='synthetic-local-proof';
 const booking=await rpc('create_my_booking_checkout',checkout,types),id=booking.primary_booking_id;assert.ok(id);tests.push('real manual deposit booking total 60 and deposit 12');
 await actor(f.cashier);await denied('unverified transfer cannot start session',()=>rpc('start_booking_session',[id]),'55000');
 stage='verify deposit';const receipt=await rpc('verify_booking_deposit_transfer',[id,shift.id,randomUUID(),'SYNTHETIC LOCAL ATTESTATION ONLY','lounge']);assert.equal(Number(receipt.collected_minor),1200);tests.push('canonical verified deposit posts 12 only');
 const started=await rpc('start_booking_session',[id]);assert.equal(started.status,'in_progress');tests.push('verified canonical partial deposit permits session start');
 stage='complete and settle';const complete=await rpc('complete_booking_session',[id,f.cashier]);assert.equal(complete.status,'completed');
 const operation=randomUUID();const cash=await rpc('checkout_booking_cash_atomic',[id,shift.id,null,operation],['uuid','uuid','bigint','uuid']);assert.equal(Number(cash.collected_minor),4800);
 const replay=await rpc('checkout_booking_cash_atomic',[id,shift.id,null,operation],['uuid','uuid','bigint','uuid']);assert.equal(replay.replayed,true);assert.equal(replay.movement_id,cash.movement_id);tests.push('final cash settlement collects remaining 48 and replays safely');
 await c.query('RESET ROLE');const totals=(await c.query(`SELECT b.total_price,b.deposit_amount,b.payment_status,b.pricing_snapshot,b.selected_activity_id,
 (SELECT sum(amount_minor) FROM private.booking_money_movements m WHERE m.booking_id=b.id) movement_minor,
 (SELECT count(*) FROM private.booking_money_movements m WHERE m.booking_id=b.id) movements,
 (SELECT sum(amount) FROM public.shift_payments s WHERE s.booking_id=b.id) shift_total,
 (SELECT amount FROM public.payments p WHERE p.booking_id=b.id) payment_total,
 (SELECT payment_method FROM public.payments p WHERE p.booking_id=b.id) method
 FROM public.bookings b WHERE b.id=$1`,[id])).rows[0];
 assert.equal(Number(totals.total_price),60);assert.equal(Number(totals.deposit_amount),12);assert.equal(Number(totals.movement_minor),6000);assert.equal(Number(totals.movements),2);assert.equal(Number(totals.shift_total),60);assert.equal(Number(totals.payment_total),60);assert.equal(totals.method,'mixed');assert.equal(totals.payment_status,'paid');assert.equal(totals.selected_activity_id,cards);assert.equal(Number(totals.pricing_snapshot.base_rate),60);tests.push('booking, aggregate payment, two movements, shifts and snapshot reconcile');
 stage='activity refund regression';await actor(f.owner);
 const request=await rpc('initiate_booking_refund',[id,cash.movement_id,1000,'SYNTHETIC ACTIVITY RETURN',randomUUID(),true],['uuid','uuid','bigint','text','uuid','boolean']);
 assert.equal(request.status,'approved_pending_return');
 await c.query('RESET ROLE');assert.equal(Number((await c.query('SELECT sum(amount_minor) n FROM private.booking_money_movements WHERE booking_id=$1',[id])).rows[0].n),6000);
 tests.push('activity refund approval creates no monetary reversal');
 await actor(f.cashier);const returnOperation=randomUUID();
 const returned=await rpc('execute_booking_refund',[request.refund_request_id,'cash','SYNTHETIC ACTUAL RETURN ATTESTATION ONLY',returnOperation,shift.id],['uuid','text','text','uuid','uuid']);
 assert.equal(Number(returned.refunded_amount_minor),1000);
 const replayReturn=await rpc('execute_booking_refund',[request.refund_request_id,'cash','SYNTHETIC ACTUAL RETURN ATTESTATION ONLY',returnOperation,shift.id],['uuid','text','text','uuid','uuid']);
 assert.equal(replayReturn.refund_movement_id,returned.refund_movement_id);tests.push('activity cash refund and same-operation retry produce one reversal');
 await c.query('RESET ROLE');const afterReturn=(await c.query(`SELECT b.total_price,b.pricing_snapshot,b.selected_activity_id,
 (SELECT sum(amount_minor) FROM private.booking_money_movements WHERE booking_id=b.id) net_minor,
 (SELECT sum(commission_minor) FROM private.booking_money_movements WHERE booking_id=b.id) commission_minor,
 (SELECT amount*100 FROM public.payments WHERE booking_id=b.id) payment_minor,
 (SELECT commission*100 FROM public.payments WHERE booking_id=b.id) payment_commission_minor,
 (SELECT sum(amount)*100 FROM public.shift_payments WHERE booking_id=b.id) shift_in_minor,
 (SELECT sum(e.amount)*100 FROM public.shift_expenses e JOIN private.booking_refund_requests r ON r.shift_expense_id=e.id WHERE r.booking_id=b.id) shift_out_minor
 FROM public.bookings b WHERE b.id=$1`,[id])).rows[0];
 assert.equal(Number(afterReturn.total_price),60);assert.equal(Number(afterReturn.pricing_snapshot.base_rate),60);assert.equal(afterReturn.selected_activity_id,cards);
 assert.equal(Number(afterReturn.net_minor),5000);assert.equal(Number(afterReturn.payment_minor),5000);assert.equal(Number(afterReturn.commission_minor),Number(afterReturn.payment_commission_minor));
 assert.equal(Number(afterReturn.shift_in_minor)-Number(afterReturn.shift_out_minor),5000);
 tests.push('activity snapshot, refund ledger, commission and shift net remain consistent');
 await c.query('ROLLBACK');
 if(flag==='--apply-local-reviewed'){stage='local reviewed apply';await c.query('BEGIN');for(const m of migrations)await c.query(m.sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,''));await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');}
 await writeFile(report,JSON.stringify({environment:status.API_URL,postgres:'17.11',tests,passed:tests.length,migrations:migrations.map(({name,sha256})=>({name,sha256})),appliedLocally:flag==='--apply-local-reviewed',financial:{total:60,verifiedSyntheticDeposit:12,finalCash:48,movements:2},evidence:'Actual PostgreSQL authenticated-role canonical RPCs and independent ledgers; synthetic attestation only, all test data rolled back; not UI or real bank verification'},null,2));console.log(tests.length+' activity discovery/financial integration groups passed; test data rolled back.');
}catch(e){await c.query('ROLLBACK');console.error('Activity financial integration stopped at '+stage+': '+(e.code??'')+' '+e.message);process.exitCode=1;}finally{await c.end();}
