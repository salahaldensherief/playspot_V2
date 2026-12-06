// Simultaneous real local GoTrue/PostgREST calls, not rendered UI acceptance.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
const [directory,report]=process.argv.slice(2),load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const s=await load('status.json'),f=await load('business-fixture.json'),accounts=await load('accounts.json');
assert.equal(s.API_URL,'http://127.0.0.1:56821');const u=new URL(s.DB_URL);assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json')),{Client}=require('pg');const c=new Client({connectionString:s.DB_URL});await c.connect();
const lounge=randomUUID(),rooms=[randomUUID(),randomUUID()],cards=randomUUID(),other=randomUUID(),tests=[];let stage='identity';
async function request(path,token,body){const r=await fetch(s.API_URL+path,{method:'POST',redirect:'error',headers:{apikey:s.ANON_KEY,Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(body),signal:AbortSignal.timeout(15000)});const value=await r.json();if(!r.ok)throw Object.assign(Error(value.message),{code:value.code});return value;}
let token;const rpc=(name,body)=>request('/rest/v1/rpc/'+name,token,body);
const start=(room,activity,operation)=>rpc('start_room_activity_open_time_session',{p_room_id:room,p_activity_id:activity,p_operation_id:operation});
try{
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');
 const owner=accounts.find(a=>a.persona==='owner'),login=await request('/auth/v1/token?grant_type=password',s.ANON_KEY,{email:owner.email,password:owner.password});assert.equal(login.user.id,f.owner);token=login.access_token;tests.push('real synthetic owner Auth');
 await c.query('BEGIN');
 await c.query("INSERT INTO public.lounges(id,owner_id,name,status,is_active,is_open,allow_open_time_sessions,allow_cash_payment,instapay_account) VALUES($1,$2,'SYNTHETIC OPEN TIME API','active',true,true,true,true,'synthetic-open@invalid')",[lounge,f.owner]);
 await c.query('INSERT INTO public.lounge_role_permissions(lounge_id,role,permission_key,is_enabled) SELECT $1,role,permission_key,is_enabled FROM public.lounge_role_permissions WHERE lounge_id=$2',[lounge,f.lounge]);
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1::uuid,'synthetic-open-race-'||$1::text,'Synthetic Cards','tabletop'),($2::uuid,'synthetic-open-race-'||$2::text,'Synthetic Other','tabletop')",[cards,other]);
 for(const room of rooms){await c.query("INSERT INTO public.rooms(id,lounge_id,name,hourly_rate_single,is_active,is_available,status,open_time_enabled,open_time_pricing_mode,open_time_minimum_minutes,open_time_rounding_minutes) VALUES($1,$2,'SYNTHETIC API OPEN TIME',100,true,true,'available',true,'same_hourly',30,15)",[room,lounge]);await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2),($1,$3)',[room,cards,other]);}
 await c.query('COMMIT');
 await rpc('open_lounge_shift',{p_lounge_id:lounge,p_starting_cash:0,p_notes:'SYNTHETIC OPEN TIME API'});
 for(const room of rooms)await rpc('configure_room_activity_rates',{p_room_id:room,p_mode:'mixed',p_entries:[{activity_id:cards,enabled:true,hourly_rate_minor:6000},{activity_id:other,enabled:true,hourly_rate_minor:9000}]});
 stage='duplicate start';const operation=randomUUID(),a=await Promise.all([start(rooms[0],cards,operation),start(rooms[0],cards,operation)]);assert.equal(a[0].booking_id,a[1].booking_id);assert.equal(a.filter(x=>x.replayed).length,1);tests.push('simultaneous duplicate start returns one booking and one replay');
 stage='mixed activity start race';const race=await Promise.allSettled([start(rooms[1],cards,randomUUID()),start(rooms[1],other,randomUUID())]);assert.equal(race.filter(x=>x.status==='fulfilled').length,1);assert.equal(race.find(x=>x.status==='rejected').reason.code,'55000');tests.push('different activities share one room occupancy writer');
 for(const room of rooms){const rows=(await c.query('SELECT id,status,selected_activity_id,open_time_pricing_snapshot FROM public.bookings WHERE room_id=$1',[room])).rows;assert.equal(rows.length,1);assert.equal(rows[0].status,'in_progress');assert.equal(Number(rows[0].open_time_pricing_snapshot.effective_hourly_rate),rows[0].selected_activity_id===cards?60:90);const closed=await rpc('complete_booking_session',{p_booking_id:rows[0].id});assert.equal(closed.status,'completed');assert.equal(closed.payment_status,'unpaid');}
 tests.push('actual trigger state matches start receipt; authorized close leaves amount uncollected');
 const sums=(await c.query('SELECT (SELECT count(*) FROM private.booking_money_movements WHERE booking_id IN (SELECT id FROM public.bookings WHERE room_id=ANY($1::uuid[]))) movements,(SELECT count(*) FROM public.payments WHERE booking_id IN (SELECT id FROM public.bookings WHERE room_id=ANY($1::uuid[]))) payments',[rooms])).rows[0];assert.equal(Number(sums.movements),0);assert.equal(Number(sums.payments),0);tests.push('start and close produce zero collections in both races');
 await writeFile(report,JSON.stringify({environment:s.API_URL,tests,passed:tests.length,syntheticRooms:rooms,evidence:'Actual concurrent authenticated API and independent SQL; synthetic rows preserved; not interactive UI or hosted compatibility'},null,2));console.log(tests.length+' authenticated Open Time concurrency groups passed');
}catch(e){await c.query('ROLLBACK');console.error('Open Time concurrency stopped at '+stage+': '+e.code+' '+e.message);process.exitCode=1;}finally{await c.end();}
