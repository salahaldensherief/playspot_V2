// Isolated, rollback-only verification; never accepts a hosted database target.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
const [directory,report]=process.argv.slice(2);
if(!directory||!report)throw Error('Usage: activity-rate-configuration.mjs PRIVATE REPORT');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'));
const {Client}=require('pg');const load=async name=>JSON.parse(await readFile(resolve(directory,name),'utf8'));
const status=await load('status.json'),fixture=await load('business-fixture.json'),url=new URL(status.DB_URL);
assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(url.protocol,'postgresql:');assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const sql=await readFile(new URL('../../supabase/migrations/20261101150330_room_activity_rate_configuration.sql',import.meta.url),'utf8');
const preview=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const c=new Client({connectionString:status.DB_URL});await c.connect();const room=fixture.room,activity=randomUUID(),otherLounge=randomUUID(),otherRoom=randomUUID();
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id,JSON.stringify({sub:id,role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const call=async(mode,entries,target=room)=>(await c.query('SELECT public.configure_room_activity_rates($1,$2,$3::jsonb) result',[target,mode,JSON.stringify(entries)])).rows[0].result;
try{
 assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 await c.query('BEGIN');await c.query(preview);
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1,$2,$3,'tabletop')",[activity,'synthetic-cards-'+activity,'Synthetic cards']);
 await c.query("INSERT INTO public.lounges(id,name,owner_id) VALUES($1,'SYNTHETIC OTHER BRANCH',$2)",[otherLounge,fixture.customer]);
 await c.query("INSERT INTO public.rooms(id,lounge_id,name) VALUES($1,$2,'SYNTHETIC OTHER ROOM')",[otherRoom,otherLounge]);
 await c.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$2)',[room,activity]);
 const assigned=(await c.query('SELECT activity_type_id id FROM public.room_activities WHERE room_id=$1',[room])).rows.map(x=>({activity_id:x.id,enabled:true,hourly_rate_minor:10000}));
 const cards=assigned.find(x=>x.activity_id===activity);cards.hourly_rate_minor=6000;
 await actor(fixture.owner);
 await c.query('RESET ROLE');await c.query('UPDATE public.rooms SET hourly_rate_single=100 WHERE id=$1',[room]);await actor(fixture.owner);
 const rate=async()=>Number((await c.query('SELECT private.resolve_room_activity_base_rate($1,$2,$3) result',[room,activity,'single'])).rows[0].result.hourly_rate);
 assert.equal((await call('unified',assigned)).mode,'unified');await c.query('RESET ROLE');assert.equal(await rate(),100);await actor(fixture.owner);
 assert.equal((await call('activity_specific',assigned)).mode,'activity_specific');await c.query('RESET ROLE');assert.equal(await rate(),60);await actor(fixture.owner);
 cards.hourly_rate_minor=null;assert.equal((await call('mixed',assigned)).mode,'mixed');await c.query('RESET ROLE');assert.equal(await rate(),100);await actor(fixture.owner);
 cards.hourly_rate_minor=6000;await call('mixed',assigned);await c.query('RESET ROLE');assert.equal(await rate(),60);await actor(fixture.owner);
 cards.hourly_rate_minor=8000;await call('mixed',assigned);await c.query('RESET ROLE');assert.equal(await rate(),80);
 assert.equal(Number((await c.query('SELECT hourly_rate_minor FROM private.room_activity_rates WHERE room_id=$1 AND activity_id=$2',[room,activity])).rows[0].hourly_rate_minor),8000);
 await c.query('SAVEPOINT disabled');await actor(fixture.owner);cards.enabled=false;await call('mixed',assigned);await c.query('RESET ROLE');await assert.rejects(rate(),e=>e.code==='23514');await c.query('ROLLBACK TO SAVEPOINT disabled');cards.enabled=true;
 await c.query('SAVEPOINT invalid');await actor(fixture.owner);await assert.rejects(call('activity_specific',assigned.map(x=>x.activity_id===activity?{...x,hourly_rate_minor:null}:x)),e=>e.code==='22023');await c.query('ROLLBACK TO SAVEPOINT invalid');
 await c.query('SAVEPOINT denied');await actor(fixture.customer);await assert.rejects(call('mixed',assigned),e=>e.code==='42501');await c.query('ROLLBACK TO SAVEPOINT denied');
 await c.query('SAVEPOINT branch');await actor(fixture.owner);await assert.rejects(call('mixed',assigned,randomUUID()),e=>e.code==='P0002');await c.query('ROLLBACK TO SAVEPOINT branch');
 await c.query('SAVEPOINT crossbranch');await actor(fixture.owner);await assert.rejects(call('mixed',[],otherRoom),e=>e.code==='42501');await c.query('ROLLBACK TO SAVEPOINT crossbranch');
 await c.query('SAVEPOINT inactive');await c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[fixture.owner]);await actor(fixture.owner);await assert.rejects(call('mixed',assigned),e=>e.code==='42501');await c.query('ROLLBACK TO SAVEPOINT inactive');
 await c.query('RESET ROLE');await c.query('ROLLBACK');
 await writeFile(report,JSON.stringify({environment:status.API_URL,postgres:'17.11',modeValidation:true,ownerConfiguration:true,baseAndActivityRates:[100,60,80],mixedFallback:true,disabledRejected:true,missingRequiredRateRejected:true,customerDenied:true,crossBranchDenied:true,inactiveOwnerDenied:true,unknownRoomRejected:true,fixturesAndMigrationRolledBack:true,quoteAndBookingIntegration:'NOT IMPLEMENTED',releaseGate:'HOLD'},null,2)+'\n');
 console.log('PASS isolated activity-rate configuration foundation; quotation/booking integration is NOT implemented.');
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Activity-rate configuration failed:',e.code??'',e.message);process.exitCode=1;}finally{await c.end();}
