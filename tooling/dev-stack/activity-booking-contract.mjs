// Actual canonical PostgreSQL checkout/trigger acceptance, local synthetic data only.
// Every mutation, including the two draft migrations, rolls back at the end.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
if(!directory||!report)throw Error('Usage: activity-booking-contract.mjs PRIVATE REPORT');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'));
const {Client}=require('pg');
const status=JSON.parse(await readFile(resolve(directory,'status.json'),'utf8'));
const f=JSON.parse(await readFile(resolve(directory,'business-fixture.json'),'utf8'));
const url=new URL(status.DB_URL);
assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const c=new Client({connectionString:status.DB_URL});await c.connect();
const room=randomUUID(),cards=randomUUID(),other=randomUUID(),tests=[];let stage='begin';
const query=async(sql,args)=>(await c.query(sql,args)).rows;
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify({...(id?{sub:id}:{}),role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const rpc=async(name,args,types)=> (await query(`SELECT to_jsonb(public.${name}(${args.map((_,i)=>'$'+(i+1)+(types?.[i]?'::'+types[i]:'')).join(',')})) result`,args))[0].result;
const entries=rate=>[{activity_id:cards,enabled:true,hourly_rate_minor:rate},{activity_id:other,enabled:true,hourly_rate_minor:9000}];
async function configure(mode,rate){await actor(f.owner);return rpc('configure_room_activity_rates',[room,mode,JSON.stringify(entries(rate))],['uuid','text','jsonb']);}
let hold,day=0;
async function acquire(person=f.customer){await actor(person);day++;const date=(await query("SELECT to_char((now() AT TIME ZONE 'Africa/Cairo')::date+$1::integer,'YYYY-MM-DD') d",[day+1]))[0].d;hold=await rpc('acquire_booking_hold',[[room],`${date}T12:00:00`,`${date}T13:00:00`,10],['uuid[]','timestamp','timestamp','integer']);assert.equal(hold.success,true);return hold;}
const requests=(activity=cards,id)=>[{room_id:room,play_mode:'single',extra_controllers:0,...(activity?{activity_id:activity}:{}),...(id?{activity_quote_id:id}:{})}];
const quote=async(req=requests())=>rpc('quote_my_booking_checkout',[hold.hold_token,JSON.stringify(req),'[]',null],['uuid','jsonb','jsonb','text']);
const book=async(req,method='manual_transfer')=>rpc('create_my_booking_checkout',[hold.hold_token,JSON.stringify(req),'[]',null,method,method==='manual_transfer'?'01000000000':null,null],['uuid','jsonb','jsonb','text','text','text','text']);
async function denied(name,action,code){await c.query('SAVEPOINT denied_case');let error;try{await action()}catch(e){error=e}await c.query('ROLLBACK TO SAVEPOINT denied_case');assert.ok(error,name+' must be denied');assert.equal(error.code,code,name+': '+error.message);tests.push(name);}
try{
 assert.match((await query('SHOW server_version'))[0].server_version,/^17\.11/);
 assert.equal((await query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok"))[0].ok,true);
 await c.query('BEGIN');await c.query("SET LOCAL statement_timeout='20s'");
 for(const name of mode==='--installed-local'?[]:['20261101150330_room_activity_rate_configuration.sql','20261101154501_activity_booking_price_contract.sql']){
  stage='migration '+name;const sql=await readFile(new URL('../../supabase/migrations/'+name,import.meta.url),'utf8');await c.query(sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,''));
 }
 stage='fixture';
 const acl=(await query("SELECT has_function_privilege('anon','public.configure_room_activity_rates(uuid,text,jsonb)','EXECUTE') anon_config,has_function_privilege('authenticated','private.price_room_interval_for_activity(uuid,date,time,time,text,uuid)','EXECUTE') client_price,has_table_privilege('authenticated','private.activity_checkout_quotes','SELECT') client_quotes,(SELECT bool_and(relrowsecurity) FROM pg_class WHERE oid IN ('private.activity_checkout_quotes'::regclass,'private.room_activity_rates'::regclass,'private.room_activity_rate_settings'::regclass)) rls"))[0];
 assert.deepEqual(acl,{anon_config:false,client_price:false,client_quotes:false,rls:true});tests.push('private pricing/quote tables and helpers deny client access with RLS');
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1::uuid,'synthetic-cards-'||$1::text,'Synthetic cards','tabletop'),($2::uuid,'synthetic-other-'||$2::text,'Synthetic other','tabletop')",[cards,other]);
 await c.query("INSERT INTO public.rooms(id,lounge_id,name,name_en,name_ar,hourly_rate_single,hourly_rate_multi,is_active,is_available,status,device_type) VALUES($1,$2,'SYNTHETIC ACTIVITY ROOM','Synthetic activity room','غرفة نشاط تجريبية',100,120,true,true,'available','PS5')",[room,f.lounge]);
 await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2),($1,$3)',[room,cards,other]);
 await c.query("UPDATE public.lounges SET opening_time=NULL,closing_time=NULL,require_deposit_for_future=true,future_deposit_percentage=20,allow_future_bookings=true,allow_request_without_shift=true,future_booking_max_days_advance=90 WHERE id=$1",[f.lounge]);
 // No fixture pricing rules/promotions apply to this new room; deactivate lounge-wide rules only within this rollback.
 await c.query('UPDATE public.pricing_rules SET is_active=false WHERE lounge_id=$1',[f.lounge]);
 await c.query('UPDATE public.promotions SET is_active=false WHERE lounge_id=$1',[f.lounge]);
 stage='pricing modes';await configure('unified',6000);await acquire();assert.equal(Number((await quote()).final_total),100);tests.push('unified quote 100');
 await configure('activity_specific',6000);await actor(f.customer);let q=await quote();assert.equal(Number(q.final_total),60);tests.push('activity-specific quote 60');
 await configure('mixed',null);await actor(f.customer);assert.equal(Number((await quote()).final_total),100);tests.push('mixed fallback 100');
 await configure('mixed',6000);await actor(f.customer);q=await quote();assert.equal(Number(q.final_total),60);assert.equal(Number(q.reservation_deposit.amount),12);tests.push('mixed override quote 60 and deposit 12');
 stage='canonical booking';const req=requests(cards,q.activity_quote_id),created=await book(req);const id=created.primary_booking_id;assert.ok(id);
 await c.query('RESET ROLE');let b=(await query('SELECT * FROM public.bookings WHERE id=$1',[id]))[0];
 assert.equal(b.selected_activity_id,cards);assert.equal(Number(b.room_price),60);assert.equal(Number(b.total_price),60);assert.equal(Number(b.pricing_snapshot.base_rate),60);assert.equal(b.pricing_snapshot.activity.activity_id,cards);tests.push('real booking and authoritative activity snapshot 60');
 assert.equal(Number((await query('SELECT count(*) n FROM private.booking_money_movements WHERE booking_id=$1',[id]))[0].n),0);
 assert.equal(Number((await query('SELECT count(*) n FROM public.payments WHERE booking_id=$1',[id]))[0].n),0);tests.push('booking does not collect money');
 await actor(f.customer);const replay=await book(req);assert.equal(replay.replayed,true);assert.equal(replay.primary_booking_id,id);tests.push('lost response returns same booking');
 await denied('changed request replay rejected',()=>book([{...req[0],extra_controllers:1}]),'22023');
 stage='owner change';await configure('mixed',8000);await c.query('RESET ROLE');await c.query('UPDATE public.bookings SET updated_at=now() WHERE id=$1',[id]);b=(await query('SELECT * FROM public.bookings WHERE id=$1',[id]))[0];assert.equal(Number(b.total_price),60);assert.equal(Number(b.pricing_snapshot.base_rate),60);tests.push('100 to 60 to 80 preserves booked 60');
 // The actual checkout retains the existing confirmed/pending cash lifecycle.
 // Deposit due is separate from collection and persisted after voucher allocation.
 tests.push('canonical booking deposit 12');
 await c.query('RESET ROLE');b=(await query('SELECT * FROM public.bookings WHERE id=$1',[id]))[0];assert.equal(b.confirmation_status,'confirmed');assert.equal(Number(b.total_price),60);assert.equal(Number(b.deposit_amount),12);
 // Separately exercise the existing moderation RPC with a synthetic pending
 // record. This is not evidence that checkout requires future moderation.
 await c.query('SAVEPOINT moderation');await c.query("UPDATE public.bookings SET confirmation_status='pending_confirmation' WHERE id=$1",[id]);await c.query('UPDATE public.lounges SET require_deposit_for_future=false,future_deposit_percentage=50 WHERE id=$1',[f.lounge]);await actor(f.owner);const moderated=await rpc('confirm_future_booking_request',[id,'confirm',null]);assert.equal(Number(moderated.deposit_amount),12);tests.push('future moderation preserves agreed deposit policy');await c.query('ROLLBACK TO SAVEPOINT moderation');
 stage='stale quote';await acquire();q=await quote();assert.equal(Number(q.final_total),80);tests.push('fresh quote 80');
 await configure('mixed',6000);await actor(f.customer);await denied('stale quote rejected',()=>book(requests(cards,q.activity_quote_id)),'40001');
 stage='denied activity';await c.query('RESET ROLE');await c.query('UPDATE private.room_activity_rates SET enabled=false WHERE room_id=$1 AND activity_id=$2',[room,cards]);await actor(f.customer);await denied('disabled activity rejected',()=>quote(),'23514');
 await c.query('RESET ROLE');await c.query('UPDATE private.room_activity_rates SET enabled=true WHERE room_id=$1 AND activity_id=$2',[room,cards]);await actor(f.customer);await denied('unassigned activity rejected',()=>quote(requests(randomUUID())),'23514');
 await actor(null);await denied('unauthenticated quote rejected',()=>quote(),'28000');await actor(f.owner);await denied('another actor hold rejected',()=>quote(),'55000');
 await c.query('RESET ROLE');await c.query('SAVEPOINT inactive');await c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[f.customer]);await actor(f.customer);await denied('inactive customer rejected',()=>quote(),'42501');await c.query('ROLLBACK TO SAVEPOINT inactive');
 await c.query('RESET ROLE');await c.query('SAVEPOINT banned');await c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[f.customer]);await actor(f.customer);await denied('auth-banned customer rejected',()=>quote(),'42501');await c.query('ROLLBACK TO SAVEPOINT banned');
 await c.query('RESET ROLE');await c.query('SAVEPOINT room_unavailable');await c.query("UPDATE public.rooms SET status='maintenance' WHERE id=$1",[room]);await actor(f.customer);await denied('maintenance room rejected',()=>quote(),'23514');await c.query('ROLLBACK TO SAVEPOINT room_unavailable');
 await actor(f.customer);await denied('customer cannot configure prices',()=>rpc('configure_room_activity_rates',[room,'mixed',JSON.stringify(entries(6000))],['uuid','text','jsonb']),'42501');
 await c.query('RESET ROLE');await c.query('SAVEPOINT wrong_branch');const foreignLounge=randomUUID(),foreignRoom=randomUUID();await c.query("INSERT INTO public.lounges(id,name,owner_id) VALUES($1,'Synthetic other branch',$2)",[foreignLounge,f.customer]);await c.query("INSERT INTO public.rooms(id,lounge_id,name) VALUES($1,$2,'Synthetic other room')",[foreignRoom,foreignLounge]);await actor(f.owner);await denied('other branch owner cannot configure prices',()=>rpc('configure_room_activity_rates',[foreignRoom,'mixed',JSON.stringify(entries(6000))],['uuid','text','jsonb']),'42501');await c.query('ROLLBACK TO SAVEPOINT wrong_branch');
 await c.query('RESET ROLE');await denied('booked activity is immutable',()=>c.query('UPDATE public.bookings SET selected_activity_id=$1 WHERE id=$2',[other,id]),'23514');
 stage='period and promotion';await c.query('RESET ROLE');await c.query('SAVEPOINT modifiers');
 await c.query("INSERT INTO public.pricing_rules(lounge_id,room_id,name_ar,name_en,start_time,end_time,adjustment_type,adjustment_value) VALUES($1,$2,'اختبار','Synthetic peak','12:30','13:00','multiplier',2)",[f.lounge,room]);
 await actor(f.customer);q=await quote();assert.equal(Number(q.final_total),90);assert.deepEqual(q.rooms[0].pricing_segments.map(s=>Number(s.rate)),[60,120]);tests.push('existing period engine applies peak to activity base');
 await c.query('RESET ROLE');await c.query("INSERT INTO public.promotions(lounge_id,room_id,title,is_room_specific,discount_type,discount_value) VALUES($1,$2,'Synthetic activity promotion',true,'percentage',10)",[f.lounge,room]);
 await actor(f.customer);q=await quote();assert.equal(Number(q.final_total),81);assert.equal(Number(q.reservation_deposit.amount),16.2);const discounted=await book(requests(cards,q.activity_quote_id));await c.query('RESET ROLE');const discountedRow=(await query('SELECT * FROM public.bookings WHERE id=$1',[discounted.primary_booking_id]))[0];assert.equal(Number(discountedRow.total_price),81);assert.equal(Number(discountedRow.room_price),90);assert.equal(Number(discountedRow.deposit_amount),16.2);tests.push('canonical promotion, peak, booking clamp and deposit agree');await c.query('ROLLBACK TO SAVEPOINT modifiers');
 stage='legacy';await actor(f.customer);const legacy=await quote(requests(null));assert.equal(Number(legacy.final_total),100);const legacyBooking=await book(requests(null),'cash');await c.query('RESET ROLE');assert.equal((await query('SELECT selected_activity_id FROM public.bookings WHERE id=$1',[legacyBooking.primary_booking_id]))[0].selected_activity_id,null);tests.push('legacy no-activity booking base 100');
 // Existing room-level hold authority is independent of the selected activity.
 stage='shared availability';await acquire();const held=hold;await actor(f.cashier);const conflict=await rpc('acquire_booking_hold',[[room],held.start_at,held.end_at,10],['uuid[]','timestamp','timestamp','integer']);assert.equal(conflict.success,false);assert.equal(conflict.error_code,'SLOT_HELD_BY_ANOTHER_USER');tests.push('different actor shares room hold schedule');
 await writeFile(report,JSON.stringify({environment:status.API_URL,postgres:'17.11',mode:mode??'transactional-migration-preview',evidence:'Real authenticated-role PostgreSQL canonical RPC and trigger execution; rollback-only, not browser/Auth UI E2E',tests,passed:tests.length,financialScenario:{base:100,agreed:60,deposit:12,newRate:80},concurrencyEvidence:'activity-booking-concurrency-20261101.json',limitations:['Frontend integration not complete','Legacy Open Time preserved; explicit activity selection is fixed-duration only']},null,2));
 console.log(`${tests.length} actual PostgreSQL activity checkout assertions passed; all mutations rolled back.`);
}catch(e){console.error(`Activity checkout failed at ${stage}: ${e.code??''} ${e.message}`);process.exitCode=1;}finally{await c.query('ROLLBACK');await c.end();}


