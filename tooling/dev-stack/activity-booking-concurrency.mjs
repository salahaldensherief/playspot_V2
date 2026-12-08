// Real local GoTrue/PostgREST requests from independent clients; synthetic rows retained.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
const [directory,report]=process.argv.slice(2);
if(!directory||!report)throw Error('Usage: activity-booking-concurrency.mjs PRIVATE REPORT');
const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const status=await load('status.json'),f=await load('business-fixture.json'),accounts=await load('accounts.json'),url=new URL(status.DB_URL);
assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json')),{Client}=require('pg');
const c=new Client({connectionString:status.DB_URL});await c.connect();
const tokens={},tests=[],rooms=[],cards=randomUUID(),other=randomUUID();let stage='local identity';
async function request(path,token,body){const r=await fetch(status.API_URL+path,{method:'POST',redirect:'error',headers:{apikey:status.ANON_KEY,Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(body),signal:AbortSignal.timeout(20000)});const data=await r.json();if(!r.ok)throw Object.assign(Error(data.message??'Local request failed'),{code:data.code,http:r.status});return data;}
const rpc=(who,name,body)=>request('/rest/v1/rpc/'+name,tokens[who],body);
const config=(room,rate)=>rpc('owner','configure_room_activity_rates',{p_room_id:room,p_mode:'mixed',p_entries:[{activity_id:cards,enabled:true,hourly_rate_minor:rate},{activity_id:other,enabled:true,hourly_rate_minor:9000}]});
let start,end;
const hold=(who,room)=>rpc(who,'acquire_booking_hold',{p_room_ids:[room],p_start_at:start,p_end_at:end,p_hold_minutes:10});
const payload=(h,room,activity,id)=>({p_hold_token:h.hold_token,p_room_requests:[{room_id:room,activity_id:activity,play_mode:'single',extra_controllers:0,...(id?{activity_quote_id:id}:{})}],p_extra_items:[],p_voucher_code:null});
const quote=(who,p)=>rpc(who,'quote_my_booking_checkout',p);
const book=(who,p)=>rpc(who,'create_my_booking_checkout',{...p,p_payment_method:'cash',p_sender_wallet_phone:null,p_receipt_url:null});
try{
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);
 for(const persona of ['owner','cashier','customer']){const a=accounts.find(x=>x.persona===persona);const r=await request('/auth/v1/token?grant_type=password',status.ANON_KEY,{email:a.email,password:a.password});assert.equal(r.user.id,a.id);tokens[persona]=r.access_token;}
 tests.push('actual GoTrue authentication owner/cashier/customer');
 stage='synthetic fixture';await c.query('BEGIN');
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1::uuid,'synthetic-concurrent-cards-'||$1::text,'Synthetic cards','tabletop'),($2::uuid,'synthetic-concurrent-other-'||$2::text,'Synthetic other','tabletop')",[cards,other]);
 for(let i=0;i<3;i++){const room=randomUUID();rooms.push(room);await c.query("INSERT INTO public.rooms(id,lounge_id,name,hourly_rate_single,hourly_rate_multi,is_active,is_available,status,device_type) VALUES($1,$2,'SYNTHETIC ACTIVITY CONCURRENCY',100,120,true,true,'available','PS5')",[room,f.lounge]);await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2),($1,$3)',[room,cards,other]);}
 await c.query('COMMIT');
 const date=(await c.query("SELECT to_char((now() AT TIME ZONE 'Africa/Cairo')::date+3,'YYYY-MM-DD') d")).rows[0].d;start=date+'T12:00:00';end=date+'T13:00:00';
 for(const room of rooms)await config(room,6000);
 stage='concurrent lost response replay';let h=await hold('customer',rooms[0]);assert.equal(h.success,true);let p=payload(h,rooms[0],cards),q=await quote('customer',p);p=payload(h,rooms[0],cards,q.activity_quote_id);
 const duplicate=await Promise.all([book('customer',p),book('customer',p)]);assert.equal(duplicate[0].primary_booking_id,duplicate[1].primary_booking_id);assert.equal(duplicate.filter(x=>x.replayed===true).length,1);tests.push('simultaneous identical confirms return one booking');
 let rows=(await c.query('SELECT id,total_price,selected_activity_id FROM public.bookings WHERE room_id=$1',[rooms[0]])).rows;assert.equal(rows.length,1);assert.equal(rows[0].selected_activity_id,cards);assert.equal(Number(rows[0].total_price),Number(q.final_total));tests.push('duplicate confirmation persists one agreed amount');
 stage='different activities same occupancy';
 async function journey(who,activity){const h=await hold(who,rooms[1]);if(h.success===false)return{denied:h.error_code};const p=payload(h,rooms[1],activity),q=await quote(who,p);return book(who,payload(h,rooms[1],activity,q.activity_quote_id));}
 const race=await Promise.allSettled([journey('customer',cards),journey('cashier',other)]);
 const won=race.filter(x=>x.status==='fulfilled'&&x.value.primary_booking_id);assert.equal(won.length,1);
 const lost=race.filter(x=>x.status==='rejected'||x.value.denied);assert.equal(lost.length,1);
 if(lost[0].status==='rejected')assert.ok(['23P01','23514'].includes(lost[0].reason.code));else assert.ok(['SLOT_HELD_BY_ANOTHER_USER','SLOT_OVERLAP_CONFLICT'].includes(lost[0].value.denied));
 assert.equal(Number((await c.query('SELECT count(*) n FROM public.bookings WHERE room_id=$1',[rooms[1]])).rows[0].n),1);tests.push('simultaneous different activities cannot double-book room');
 stage='owner rate change races confirmation';h=await hold('customer',rooms[2]);p=payload(h,rooms[2],cards);q=await quote('customer',p);p=payload(h,rooms[2],cards,q.activity_quote_id);
 const changeRace=await Promise.allSettled([config(rooms[2],8000),book('customer',p)]);assert.equal(changeRace[0].status,'fulfilled');
 if(changeRace[1].status==='rejected'){assert.equal(changeRace[1].reason.code,'40001');assert.equal(Number((await c.query('SELECT count(*) n FROM public.bookings WHERE room_id=$1',[rooms[2]])).rows[0].n),0);}else{assert.equal(Number(changeRace[1].value.quote.final_total),Number(q.final_total));const saved=(await c.query('SELECT pricing_snapshot FROM public.bookings WHERE room_id=$1',[rooms[2]])).rows[0];assert.equal(Number(saved.pricing_snapshot.base_rate),60);}
 tests.push('configuration/confirmation race never silently accepts changed tariff');
 stage='financial no collection';assert.equal(Number((await c.query('SELECT count(*) n FROM private.booking_money_movements WHERE booking_id IN (SELECT id FROM public.bookings WHERE room_id=ANY($1::uuid[]))',[rooms])).rows[0].n),0);assert.equal(Number((await c.query('SELECT count(*) n FROM public.payments WHERE booking_id IN (SELECT id FROM public.bookings WHERE room_id=ANY($1::uuid[]))',[rooms])).rows[0].n),0);tests.push('concurrent reservations create no collection/payment entries');
 await writeFile(report,JSON.stringify({environment:status.API_URL,evidence:'Real local GoTrue JWT + simultaneous PostgREST requests and independent PostgreSQL assertions; not interactive UI E2E',tests,passed:tests.length,syntheticRooms:rooms,priceRace:changeRace[1].status,hostedAccess:false},null,2));console.log(tests.length+' authenticated API/concurrency groups passed. Synthetic records preserved.');
}catch(e){await c.query('ROLLBACK');console.error('Activity concurrency stopped at '+stage+': '+(e.code??'')+' '+e.message);process.exitCode=1;}finally{await c.end();}
