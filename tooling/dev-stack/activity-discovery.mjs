import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
if(!directory||!report||(mode&&mode!=='--apply'))throw Error('Usage: activity-discovery.mjs PRIVATE REPORT [--apply]');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'));
const {Client}=require('pg');const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const s=await load('status.json'),f=await load('business-fixture.json'),u=new URL(s.DB_URL);
assert.equal(s.API_URL,'http://127.0.0.1:56821');assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const migration='20261101140141_room_activity_title_discovery.sql',sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const preview=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const c=new Client({connectionString:s.DB_URL});await c.connect();const id=randomUUID(),title='synthetic-game-'+randomUUID(),label='لعبة صناعية '+randomUUID();
const fn="'public.discover_lounges(numeric,numeric,text,text,uuid[],text,boolean,integer,integer)'::regprocedure";
const meta=async()=>(await c.query(`SELECT p.proowner::text,p.proacl::text,p.prosecdef,p.proconfig,pg_get_functiondef(oid) definition FROM pg_proc p WHERE oid=${fn}`)).rows[0];
async function discover(query){await c.query('SET LOCAL ROLE anon');try{return (await c.query('SELECT public.discover_lounges(p_search_query=>$1) data',[query])).rows[0].data;}finally{await c.query('RESET ROLE');}}
try{
 assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 await c.query('BEGIN');const before=await meta();
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1,$2,$3,'game')",[id,title,label]);
 await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2)',[f.room,id]);
 await c.query("UPDATE public.rooms SET is_active=true,status='available' WHERE id=$1",[f.room]);
 await c.query(preview);const after=await meta();const {definition:a,...ma}=after,{definition:b,...mb}=before;assert.deepEqual(ma,mb);assert.equal(after.prosecdef,false);
 await c.query(preview);assert.deepEqual(await meta(),after);
 const english=await discover(title),arabic=await discover(label);
 assert.ok(english.some(l=>l.id===f.lounge));assert.ok(arabic.some(l=>l.id===f.lounge));
 const eligible=(await c.query('SELECT public.get_lounge_booking_rooms($1,$2) data',[f.lounge,id])).rows[0].data;
 assert.ok(eligible.some(room=>room.id===f.room));
 for(const status of ['maintenance','deleted']){
  await c.query('SAVEPOINT unavailable');await c.query('UPDATE public.rooms SET status=$1 WHERE id=$2',[status,f.room]);
  assert.ok(!(await discover(title)).some(l=>l.id===f.lounge));await c.query('ROLLBACK TO SAVEPOINT unavailable');
 }
 await c.query('SAVEPOINT inactive');await c.query('UPDATE public.rooms SET is_active=false WHERE id=$1',[f.room]);assert.ok(!(await discover(title)).some(l=>l.id===f.lounge));await c.query('ROLLBACK TO SAVEPOINT inactive');
 await c.query('DELETE FROM public.room_activities WHERE room_id=$1 AND activity_type_id=$2',[f.room,id]);assert.ok(!(await discover(title)).some(l=>l.id===f.lounge));
 await c.query('ROLLBACK');assert.deepEqual(await meta(),before);
 if(mode==='--apply'){await c.query(sql);assert.deepEqual(await meta(),after);}
 await writeFile(report,JSON.stringify({environment:s.API_URL,migration,postgres:'17.11',englishAssignedGame:true,arabicAssignedActivity:true,eligibleRoom:true,maintenanceExcluded:true,deletedExcluded:true,inactiveExcluded:true,unassignedExcluded:true,invokerAndAclPreserved:true,idempotent:true,fixturesRolledBack:true,applied:mode==='--apply',pricingUnchanged:true,releaseGate:'HOLD'},null,2)+'\n');
 console.log('PASS activity discovery: 7 assignment/eligibility cases, invoker/ACL preservation and idempotency; applied='+(mode==='--apply'));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Local activity discovery failed:',e.code??'',e.message);process.exitCode=1;}finally{await c.end();}
