// Rollback-only synthetic room edits; --apply installs only the new reviewed delta.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
if(!directory||!report||(mode&&mode!=='--apply'))throw Error('Usage: room-partial-save.mjs PRIVATE REPORT [--apply]');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'));
const {Client}=require('pg');const load=async name=>JSON.parse(await readFile(resolve(directory,name),'utf8'));
const status=await load('status.json'),f=await load('business-fixture.json'),u=new URL(status.DB_URL);
assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(u.protocol,'postgresql:');assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const migration='20261101145645_room_partial_save_preserves_equipment.sql';
const sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const preview=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const c=new Client({connectionString:status.DB_URL});await c.connect();
const sig="'public.save_lounge_room_v2(jsonb,uuid[])'::regprocedure";
const metadata=async()=>(await c.query(`SELECT p.oid::text,p.proowner::text,p.proacl::text,p.prosecdef,p.proconfig,pg_get_functiondef(p.oid) definition FROM pg_proc p WHERE p.oid=${sig}`)).rows[0];
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id,JSON.stringify({sub:id,role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const getRoom=async()=>(await c.query('SELECT requires_screen,requires_controllers,screen_size,controllers_count,extra_controller_price,hourly_rate_single,hourly_rate_multi,resource_type,pricing_model,status FROM public.rooms WHERE id=$1',[f.room])).rows[0];
const save=async(payload,activities)=>(await c.query('SELECT public.save_lounge_room_v2($1::jsonb,$2::uuid[]) data',[JSON.stringify(payload),activities])).rows[0].data;
try{
 assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 await c.query('BEGIN');const before=await metadata();
 await c.query("UPDATE public.rooms SET requires_screen=true,requires_controllers=true,screen_size='55',controllers_count=4,extra_controller_price=12,hourly_rate_single=100,hourly_rate_multi=150,resource_type='console',status='available' WHERE id=$1",[f.room]);
 const expected=await getRoom(),ids=(await c.query('SELECT activity_type_id FROM public.room_activities WHERE room_id=$1',[f.room])).rows.map(x=>x.activity_type_id);
 const payload={id:f.room,lounge_id:f.lounge,name_en:'LOCAL ROOM PARTIAL SAVE'};
 await c.query('SAVEPOINT reproduce');await actor(f.owner);
 let oldResult=null;
 if(!before.definition.includes('room_partial_save_preserves_equipment_v1')){
  await save(payload,ids);await c.query('RESET ROLE');oldResult=await getRoom();
  assert.notDeepEqual(oldResult,expected);
 }
 await c.query('ROLLBACK TO SAVEPOINT reproduce');await c.query(preview);
 const after=await metadata();const {definition:a,...ma}=after,{definition:b,...mb}=before;assert.deepEqual(ma,mb);
 await c.query(preview);assert.deepEqual(await metadata(),after);
 await actor(f.owner);assert.equal((await save(payload,ids)).success,true);await c.query('RESET ROLE');assert.deepEqual(await getRoom(),expected);
 await c.query('SAVEPOINT removal');await actor(f.owner);
 await save({...payload,requires_screen:false,requires_controllers:false},ids);await c.query('RESET ROLE');
 const removed=await getRoom();assert.equal(removed.requires_screen,false);assert.equal(removed.requires_controllers,false);assert.equal(removed.controllers_count,0);assert.equal(removed.screen_size,null);
 await c.query('ROLLBACK TO SAVEPOINT removal');
 await c.query('SAVEPOINT denied');await actor(f.customer);await assert.rejects(save(payload,ids),e=>e.code==='42501');await c.query('ROLLBACK TO SAVEPOINT denied');
 await c.query('SAVEPOINT branch');await actor(f.owner);await assert.rejects(save({...payload,lounge_id:randomUUID()},ids),e=>e.code==='42501');await c.query('ROLLBACK TO SAVEPOINT branch');
 await c.query('SAVEPOINT inactive');await c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[f.owner]);await actor(f.owner);await assert.rejects(save(payload,ids),e=>e.code==='42501');await c.query('ROLLBACK TO SAVEPOINT inactive');
 await c.query('RESET ROLE');await c.query('ROLLBACK');assert.deepEqual(await metadata(),before);
 if(mode==='--apply'){await c.query(sql);assert.deepEqual(await metadata(),after);}
 await writeFile(report,JSON.stringify({environment:status.API_URL,postgres:'17.11',migration,oldPartialLossReproduced:oldResult!==null,partialSavePreservesEquipmentAndRates:true,explicitRemovalPreserved:true,unauthorizedCustomerDenied:true,wrongBranchDenied:true,inactiveOwnerDenied:true,metadataAndAclPreserved:true,idempotent:true,fixtureRolledBack:true,applied:mode==='--apply',releaseGate:'HOLD'},null,2)+'\n');
 console.log('PASS partial room save: preserved equipment/rates, explicit removal, customer and branch denial, ACL and idempotency; applied='+(mode==='--apply'));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Local room partial-save test failed:',e.code??'',e.message);process.exitCode=1;}finally{await c.end();}
