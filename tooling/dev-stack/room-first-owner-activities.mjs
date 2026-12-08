// Room-first regression on the existing disposable stack. No historical replay.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID,createHash} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
assert.ok(!mode||['--apply','--installed-local'].includes(mode));
const load=async x=>JSON.parse(await readFile(resolve(directory,x),'utf8'));
const s=await load('status.json'),f=await load('business-fixture.json');
const u=new URL(s.DB_URL);assert.equal(s.API_URL,'http://127.0.0.1:56821');assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const {Client}=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'))('pg');
const c=new Client({connectionString:s.DB_URL});await c.connect();
const migration='20261103152000_owner_scoped_room_activities.sql';
const sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const preview=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const quoteMigration='20261103154000_room_first_checkout_quote.sql';
const quoteSql=await readFile(new URL('../../supabase/migrations/'+quoteMigration,import.meta.url),'utf8');
const quotePreview=quoteSql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const tests=[],room=randomUUID(),otherLounge=randomUUID(),otherRoom=randomUUID();let stage='setup';
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify({...(id?{sub:id}:{}),role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const rpc=async(name,args,types)=>(await c.query(`SELECT to_jsonb(public.${name}(${args.map((_,i)=>'$'+(i+1)+'::'+types[i]).join(',')})) r`,args)).rows[0].r;
async function denied(name,fn,code='42501'){await c.query('SAVEPOINT denied');let error;try{await fn();}catch(e){error=e;}await c.query('ROLLBACK TO SAVEPOINT denied');assert.equal(error?.code,code,name+': '+error?.message);tests.push(name);}
const activity={name:'cards',label:'LOCAL Owner Cards',category:'board_game',requires_screen:false,requires_controllers:false};
const saveActivity=(lounge=f.lounge,value=activity)=>rpc('save_owner_room_activity',[lounge,JSON.stringify(value)],['uuid','jsonb']);
const saveRoom=(value,ids=[])=>rpc('save_lounge_room_v2',[JSON.stringify(value),ids],['jsonb','uuid[]']);
let applied=false;
try{
 assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');
 await c.query('BEGIN');await c.query("SET LOCAL statement_timeout='30s'; SET LOCAL lock_timeout='5s'");
 if(mode!=='--installed-local'){await c.query(preview);await c.query(quotePreview);}
 await c.query(quotePreview); // replay-safe migration, not a second pricing engine
 const global=(await c.query('SELECT id FROM public.activity_types WHERE lounge_id IS NULL LIMIT 1')).rows[0].id;
 await c.query("INSERT INTO public.lounges(id,name,owner_id) VALUES($1,'LOCAL Foreign Room-first',$2)",[otherLounge,f.customer]);
 await c.query("INSERT INTO public.rooms(id,lounge_id,name) VALUES($1,$2,'LOCAL Foreign Room')",[otherRoom,otherLounge]);
 await actor(f.owner);const created=await saveActivity();assert.equal(created.lounge_id,f.lounge);tests.push('owner creates custom activity in owned lounge');
 const updated=await saveActivity(f.lounge,{...activity,id:created.id,label:'LOCAL Updated Cards'});assert.equal(updated.id,created.id);assert.equal(updated.label,'LOCAL Updated Cards');tests.push('owner edits custom activity without replacing identity');
 await denied('owner cannot edit global catalogue',()=>saveActivity(f.lounge,{...activity,id:global}));
 await denied('owner cannot create in foreign lounge',()=>saveActivity(otherLounge));
 await actor(f.cashier);await denied('cashier cannot create owner catalogue',()=>saveActivity());
 await actor(f.customer);await denied('customer cannot create catalogue',()=>saveActivity());
 await actor(null);await denied('missing authenticated identity',()=>saveActivity(),'28000');
 await c.query('RESET ROLE');await c.query('SAVEPOINT blocked');await c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[f.owner]);await actor(f.owner);await denied('inactive owner cannot create',()=>saveActivity());await c.query('ROLLBACK TO SAVEPOINT blocked');
 await c.query('RESET ROLE');await c.query('SAVEPOINT blocked');await c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[f.owner]);await actor(f.owner);await denied('Auth banned owner cannot create',()=>saveActivity());await c.query('ROLLBACK TO SAVEPOINT blocked');
 stage='zero-activity room';await actor(f.owner);
 const roomData={id:room,lounge_id:f.lounge,name_en:'LOCAL Room First',hourly_rate_single:100,hourly_rate_multi:100,requires_screen:false,requires_controllers:false,resource_type:'other',pricing_model:'per_room_hour',images:[],features_ar:[],features_en:[]};
 assert.equal((await saveRoom(roomData)).activities_count,0);tests.push('owner creates non-gaming room with zero activities');
 await c.query('RESET ROLE');assert.equal((await c.query('SELECT count(*) n FROM public.room_activities WHERE room_id=$1',[room])).rows[0].n,'0');
 await c.query("UPDATE public.lounges SET opening_time=NULL,closing_time=NULL,require_deposit_for_future=true,future_deposit_percentage=20,allow_future_bookings=true,allow_request_without_shift=true,future_booking_max_days_advance=90 WHERE id=$1",[f.lounge]);
 await c.query('UPDATE public.pricing_rules SET is_active=false WHERE lounge_id=$1',[f.lounge]);await c.query('UPDATE public.promotions SET is_active=false WHERE lounge_id=$1',[f.lounge]);
 const hold=async day=>{await actor(f.customer);const date=(await c.query("SELECT to_char((now() AT TIME ZONE 'Africa/Cairo')::date+$1::integer,'YYYY-MM-DD') d",[day])).rows[0].d;return rpc('acquire_booking_hold',[[room],date+'T12:00:00',date+'T13:00:00',10],['uuid[]','timestamp','timestamp','integer']);};
 const request=()=>[{room_id:room,play_mode:'single',extra_controllers:0}];
 const quote=(h,rooms)=>rpc('quote_my_booking_checkout',[h.hold_token,JSON.stringify(rooms),'[]',null],['uuid','jsonb','jsonb','text']);
 const book=(h,rooms)=>rpc('create_my_booking_checkout',[h.hold_token,JSON.stringify(rooms),'[]',null,'manual_transfer','01000000000',null],['uuid','jsonb','jsonb','text','text','text','text']);
 stage='room-only hold/quote';const h=await hold(30);assert.equal(h.success,true);const q=await quote(h,request());assert.equal(Number(q.final_total),100);assert.equal(Number(q.reservation_deposit.amount),20);tests.push('zero-activity room authoritative quote100 deposit20');
 const roomRequest=[{...request()[0],activity_quote_id:q.activity_quote_id}];
 stage='room-only create';const booking=await book(h,roomRequest);assert.ok(booking.primary_booking_id);
 stage='room-only replay';assert.equal((await book(h,roomRequest)).primary_booking_id,booking.primary_booking_id);tests.push('room-only booking and lost-response retry use canonical checkout');
 await denied('room-only replay changed request rejected',()=>book(h,[{...roomRequest[0],extra_controllers:1}]),'22023');
 await c.query('RESET ROLE');const old=(await c.query('SELECT selected_activity_id,total_price FROM public.bookings WHERE id=$1',[booking.primary_booking_id])).rows[0];assert.equal(old.selected_activity_id,null);assert.equal(Number(old.total_price),100);
 stage='custom pricing';await actor(f.owner);await saveRoom(roomData,[created.id]);
 await rpc('configure_room_activity_rates',[room,'mixed',JSON.stringify([{activity_id:created.id,enabled:true,hourly_rate_minor:6000}])],['uuid','text','jsonb']);
 const h2=await hold(31),req=[{...request()[0],activity_id:created.id}],q2=await quote(h2,req);assert.equal(Number(q2.final_total),60);assert.equal(Number(q2.reservation_deposit.amount),12);
 req[0].activity_quote_id=q2.activity_quote_id;const agreed=await book(h2,req);tests.push('owner custom activity participates in canonical quote60 deposit12 and booking');
 await actor(f.owner);await rpc('configure_room_activity_rates',[room,'mixed',JSON.stringify([{activity_id:created.id,enabled:true,hourly_rate_minor:8000}])],['uuid','text','jsonb']);
 await saveRoom(roomData,[]);await c.query('RESET ROLE');const immutable=(await c.query('SELECT selected_activity_id,total_price,pricing_snapshot FROM public.bookings WHERE id=$1',[agreed.primary_booking_id])).rows[0];assert.equal(Number(immutable.total_price),60);assert.equal(Number(immutable.pricing_snapshot.base_rate),60);assert.equal(immutable.selected_activity_id,created.id);tests.push('removing assignments/changing rate80 preserves existing agreed60');
 await actor(f.customer);const h3=await hold(32),q3=await quote(h3,request());assert.equal(Number(q3.final_total),100);tests.push('room remains bookable at base100 after all assignments removed');
 await actor(f.owner);await saveRoom({...roomData,hourly_rate_single:110},[]);
 await actor(f.customer);await denied('room-only stale quote rejected after owner price change',()=>book(h3,[{...request()[0],activity_quote_id:q3.activity_quote_id}]),'40001');
 await c.query('RESET ROLE');await c.query('UPDATE public.bookings SET updated_at=now() WHERE id=$1',[booking.primary_booking_id]);
 assert.equal(Number((await c.query('SELECT total_price FROM public.bookings WHERE id=$1',[booking.primary_booking_id])).rows[0].total_price),100);tests.push('existing room-only agreement100 survives base-price110 and booking update');
 await c.query('RESET ROLE');await denied('foreign activity assignment denied at data boundary',()=>c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2)',[otherRoom,created.id]),'23514');
 await denied('custom activity ownership cannot move',()=>c.query('UPDATE public.activity_types SET lounge_id=$1 WHERE id=$2',[otherLounge,created.id]),'23514');
 await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2)',[room,created.id]);
 await denied('room move cannot bypass activity scope',()=>c.query('UPDATE public.rooms SET lounge_id=$1 WHERE id=$2',[otherLounge,room]),'23514');
 for(const id of [agreed.primary_booking_id,booking.primary_booking_id]){
  assert.equal((await c.query('SELECT count(*) n FROM private.booking_money_movements WHERE booking_id=$1',[id])).rows[0].n,'0');assert.equal((await c.query('SELECT count(*) n FROM public.payments WHERE booking_id=$1',[id])).rows[0].n,'0');
 }tests.push('request/quote/confirmation never invent a collection');
 await c.query('ROLLBACK');
 if(mode==='--apply'){await c.query(sql);await c.query(quoteSql);applied=true;}
 await writeFile(report,JSON.stringify({environment:s.API_URL,migration,quoteMigration,migrationSha256:createHash('sha256').update(sql).digest('hex'),tests,passed:tests.length,applied,allFixtureMutationsRolledBack:true,evidence:'Isolated PostgreSQL authenticated roles and canonical RPCs; not interactive UI acceptance',releaseGate:'HOLD'},null,2)+'\n');
 console.log(JSON.stringify({passed:tests.length,applied,report}));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Room-first test failed at '+stage+': '+e.code+' '+e.message);process.exitCode=1;}finally{await c.end();}
