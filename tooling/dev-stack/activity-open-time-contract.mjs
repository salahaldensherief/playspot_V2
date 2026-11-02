// Real local PostgreSQL RPCs with synthetic rows, rolled back after each run.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID,createHash} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const status=await load('status.json'),f=await load('business-fixture.json'),url=new URL(status.DB_URL);
assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json')),{Client}=require('pg');
const c=new Client({connectionString:status.DB_URL});await c.connect();
const migration='20261102153154_activity_open_time_contract.sql',sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const tests=[],room=randomUUID(),cards=randomUUID(),operation=randomUUID();let stage='setup';
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify({...(id?{sub:id}:{}),role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const rpc=async(name,args,types)=>(await c.query(`SELECT to_jsonb(public.${name}(${args.map((_,i)=>'$'+(i+1)+(types?.[i]?'::'+types[i]:'')).join(',')})) r`,args)).rows[0].r;
async function denied(name,fn,code){await c.query('SAVEPOINT denied');let error;try{await fn()}catch(e){error=e}await c.query('ROLLBACK TO SAVEPOINT denied');assert.equal(error?.code,code,name+': '+error?.message);tests.push(name);}
const configure=async rate=>{await actor(f.owner);return rpc('configure_room_activity_rates',[room,'mixed',JSON.stringify([{activity_id:cards,enabled:true,hourly_rate_minor:rate}])],['uuid','text','jsonb']);};
const start=(op=operation,revision=null)=>rpc('start_room_activity_open_time_session',[room,cards,op,'SYNTHETIC',null,'single',revision],['uuid','uuid','uuid','text','text','text','bigint']);
try{
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');
 await c.query('BEGIN');if(mode!=='--installed-local')await c.query(sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,''));
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1::uuid,'synthetic-open-'||$1::text,'Synthetic Cards','tabletop')",[cards]);
 await c.query("INSERT INTO public.rooms(id,lounge_id,name,hourly_rate_single,hourly_rate_multi,is_active,is_available,status,device_type,open_time_enabled,open_time_pricing_mode,open_time_minimum_minutes,open_time_rounding_minutes,open_time_max_minutes) VALUES($1,$2,'SYNTHETIC OPEN ACTIVITY',100,120,true,true,'available','PS5',true,'same_hourly',30,15,720)",[room,f.lounge]);
 await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2)',[room,cards]);
 await c.query('UPDATE public.lounges SET allow_open_time_sessions=true WHERE id=$1',[f.lounge]);
 const config=await configure(6000);
 // Walk-in creation already requires bookings.manage as well as session control.
 await rpc('set_staff_permission',[f.lounge,f.cashier,'bookings.manage',true]);
 await actor(f.cashier);const shift=await rpc('open_lounge_shift',[f.lounge,0,'SYNTHETIC OPEN ACTIVITY']);
 await actor(f.customer);await denied('customer cannot start activity Open Time',()=>start(),'42501');
 await actor(null);await denied('missing identity cannot start activity Open Time',()=>start(),'28000');
 await actor(f.cashier);await denied('stale activity revision requires explicit refresh',()=>start(randomUUID(),0),'40001');
 stage='start';const started=await start(operation,config.revision);assert.equal(started.selected_activity_id,cards);assert.equal(Number(started.open_time_pricing_snapshot.effective_hourly_rate),60);assert.equal(started.is_open_time,true);const id=started.booking_id;tests.push('canonical Open Time start agrees activity rate 60 from base 100');
 const replay=await start(operation,config.revision);assert.equal(replay.booking_id,id);assert.equal(replay.replayed,true);tests.push('lost start response retry returns same booking');
 await denied('changed start request cannot reuse operation',()=>rpc('start_room_activity_open_time_session',[room,cards,operation,'CHANGED',null,'single',config.revision],['uuid','uuid','uuid','text','text','text','bigint']),'22023');
 await denied('second activity session cannot occupy same room',()=>start(randomUUID()),'55000');
 await configure(8000);await c.query('RESET ROLE');let row=(await c.query('SELECT * FROM public.bookings WHERE id=$1',[id])).rows[0];assert.equal(Number(row.open_time_pricing_snapshot.effective_hourly_rate),60);assert.equal(Number(row.pricing_snapshot.base_rate),60);assert.equal(row.selected_activity_id,cards);tests.push('rate change 60 to 80 preserves started session agreement');
 assert.equal((await c.query('SELECT count(*) n FROM private.booking_money_movements WHERE booking_id=$1',[id])).rows[0].n,'0');tests.push('Open Time start does not collect money');
 // Simulate authoritative elapsed time only in this rollback-only test.
 await c.query("UPDATE public.bookings SET open_time_started_at=now()-interval '31 minutes',date=((now()-interval '31 minutes') AT TIME ZONE 'Africa/Cairo')::date,start_time=((now()-interval '31 minutes') AT TIME ZONE 'Africa/Cairo')::time,addons_total=12,addons_price=12 WHERE id=$1",[id]);
 // A forged snapshot update must not replace the agreed one.
 await c.query("UPDATE public.bookings SET open_time_pricing_snapshot=jsonb_build_object('effective_hourly_rate',999),pricing_snapshot='{}'::jsonb WHERE id=$1",[id]);
 await actor(f.cashier);stage='close';const closed=await rpc('complete_booking_session',[id,f.cashier]);assert.equal(Number(closed.final_total),57);assert.equal(Number(closed.amount_due),57);assert.equal(closed.payment_status,'unpaid');tests.push('31 elapsed minutes round to 45 at agreed 60 plus committed addons 12; ending collects nothing');
 const duplicate=await rpc('complete_booking_session',[id,f.cashier]);assert.equal(duplicate.idempotent,true);assert.equal(Number(duplicate.final_total),57);tests.push('duplicate close retains final total');
 const collection=randomUUID(),cash=await rpc('checkout_booking_cash_atomic',[id,shift.id,null,collection],['uuid','uuid','bigint','uuid']);assert.equal(Number(cash.collected_minor),5700);
 const cashReplay=await rpc('checkout_booking_cash_atomic',[id,shift.id,null,collection],['uuid','uuid','bigint','uuid']);assert.equal(cashReplay.movement_id,cash.movement_id);tests.push('final canonical cash collection and replay settle 57 once');
 await c.query('RESET ROLE');row=(await c.query(`SELECT b.*, (SELECT sum(amount_minor) FROM private.booking_money_movements WHERE booking_id=b.id) collected_minor,
 (SELECT sum(commission_minor) FROM private.booking_money_movements WHERE booking_id=b.id) commission_minor,
 (SELECT commission*100 FROM public.payments WHERE booking_id=b.id) payment_commission_minor,
 (SELECT net_to_lounge*100 FROM public.payments WHERE booking_id=b.id) lounge_net_minor,
 (SELECT amount FROM public.payments WHERE booking_id=b.id) payment_total,
 (SELECT sum(amount) FROM public.shift_payments WHERE booking_id=b.id) shift_total FROM public.bookings b WHERE id=$1`,[id])).rows[0];
 assert.equal(Number(row.duration_minutes),45);assert.equal(Number(row.total_price),57);assert.equal(Number(row.room_price),45);assert.equal(Number(row.collected_minor),5700);assert.equal(Number(row.payment_total),57);assert.equal(Number(row.shift_total),57);assert.equal(Number(row.pricing_snapshot.base_rate),60);assert.equal(row.payment_status,'paid');
 assert.equal(Number(row.commission_minor),Number(row.payment_commission_minor));assert.equal(Number(row.commission_minor)+Number(row.lounge_net_minor),5700);tests.push('booking, immutable snapshot, payment, movements, commission and shift reconcile');
 // Policy precedence and maximum remain those of the canonical Open Time engine.
 stage='policy precedence';for(const [name,settings,expected] of [['custom hourly',"open_time_pricing_mode='custom_hourly',open_time_custom_hourly_rate=50",50],['percentage',"open_time_pricing_mode='hourly_plus_percentage',open_time_price_multiplier=1.25",100]]){
  await c.query('SAVEPOINT policy');await c.query('UPDATE public.rooms SET '+settings+' WHERE id=$1',[room]);await actor(f.cashier);const s=await start(randomUUID());assert.equal(Number(s.open_time_pricing_snapshot.effective_hourly_rate),expected);await c.query('ROLLBACK TO SAVEPOINT policy');tests.push(name+' mode uses frozen canonical Open Time policy');
 }
 await c.query('RESET ROLE');await c.query('SAVEPOINT maximum');const maxRoom=randomUUID();
 await c.query("INSERT INTO public.rooms(id,lounge_id,name,hourly_rate_single,is_active,is_available,status,open_time_enabled,open_time_minimum_minutes,open_time_rounding_minutes,open_time_max_minutes) VALUES($1,$2,'SYNTHETIC MAXIMUM',100,true,true,'available',true,30,15,60)",[maxRoom,f.lounge]);await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2)',[maxRoom,cards]);await actor(f.owner);await rpc('configure_room_activity_rates',[maxRoom,'mixed',JSON.stringify([{activity_id:cards,enabled:true,hourly_rate_minor:8000}])],['uuid','text','jsonb']);await actor(f.cashier);
 const capped=await rpc('start_room_activity_open_time_session',[maxRoom,cards,randomUUID()],['uuid','uuid','uuid']);await c.query('RESET ROLE');
 await c.query("UPDATE public.bookings SET open_time_started_at=now()-interval '181 minutes',date=((now()-interval '181 minutes') AT TIME ZONE 'Africa/Cairo')::date,start_time=((now()-interval '181 minutes') AT TIME ZONE 'Africa/Cairo')::time WHERE id=$1",[capped.booking_id]);
 await actor(f.cashier);const capClose=await rpc('complete_booking_session',[capped.booking_id,f.cashier]);assert.equal(Number(capClose.final_total),80);await c.query('RESET ROLE');assert.equal(Number((await c.query('SELECT duration_minutes FROM public.bookings WHERE id=$1',[capped.booking_id])).rows[0].duration_minutes),60);await c.query('ROLLBACK TO SAVEPOINT maximum');tests.push('maximum duration caps billing using frozen policy');
 await c.query('RESET ROLE');await c.query('SAVEPOINT disabled');await c.query('UPDATE private.room_activity_rates SET enabled=false WHERE room_id=$1',[room]);await actor(f.cashier);await denied('disabled activity rejected',()=>start(randomUUID()),'23514');await c.query('ROLLBACK TO SAVEPOINT disabled');
 await c.query('RESET ROLE');await c.query('SAVEPOINT banned');await c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[f.cashier]);await actor(f.cashier);await denied('banned cashier cannot replay start receipt',()=>start(operation,config.revision),'42501');await c.query('ROLLBACK TO SAVEPOINT banned');
 await actor(f.cashier);const legacy=await rpc('start_open_time_session',[room,null,null,'single']);assert.equal(legacy.selected_activity_id,null);assert.equal(Number(legacy.open_time_pricing_snapshot.base_hourly_rate),100);tests.push('legacy four-argument start retains room base rate');
 await c.query('ROLLBACK');
 if(mode==='--apply-local-reviewed'){stage='apply reviewed change';await c.query(sql);await c.query("NOTIFY pgrst,'reload schema'");}
 await writeFile(report,JSON.stringify({environment:status.API_URL,tests,passed:tests.length,migration,sha256:createHash('sha256').update(sql).digest('hex'),appliedLocally:mode==='--apply-local-reviewed',evidence:'Real isolated PostgreSQL authenticated-role RPCs, all synthetic data rolled back; not browser or device acceptance'},null,2));console.log(tests.length+' activity Open Time groups passed');
}catch(e){await c.query('ROLLBACK');console.error('Activity Open Time failed at '+stage+': '+e.code+' '+e.message);process.exitCode=1;}finally{await c.end();}
