// Real PostgreSQL authorization checks against ONLY the existing synthetic stack.
// Fixtures and preview migration are rolled back; --apply commits only this delta.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID,createHash} from 'node:crypto';
const [directory,report,...options]=process.argv.slice(2);
if(!directory||!report||options.some(option=>option!=='--apply'))throw Error('Usage: live-read-authorization.mjs PRIVATE_DIRECTORY REPORT_JSON [--apply]');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'));
const {Client}=require('pg');
const load=async name=>JSON.parse(await readFile(resolve(directory,name),'utf8'));
const status=await load('status.json'),fixture=await load('business-fixture.json');
assert.equal(status.API_URL,'http://127.0.0.1:56821');
const url=new URL(status.DB_URL);
assert.equal(url.protocol,'postgresql:');assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const migration='20261101133717_live_bookings_active_actor_guard.sql';
const sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const previewSql=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const hash=value=>createHash('sha256').update(value).digest('hex');
const c=new Client({connectionString:status.DB_URL});await c.connect();
const results=[];
const metadata=async()=> (await c.query(`SELECT pg_get_functiondef(p.oid) definition,p.oid::text,
 p.proowner::regrole::text owner,p.proacl::text acl,p.prosecdef,p.proconfig,
 pg_get_function_identity_arguments(p.oid) arguments,pg_get_function_result(p.oid) result
 FROM pg_proc p WHERE p.oid='public.get_live_bookings_with_items(uuid)'::regprocedure`)).rows[0];
async function actor(id,role='authenticated'){
 await c.query('RESET ROLE');
 await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify(id?{sub:id,role}:{role})]);
 await c.query(role==='anon'?'SET LOCAL ROLE anon':role==='service_role'?'SET LOCAL ROLE service_role':'SET LOCAL ROLE authenticated');
}
const read=async(lounge=fixture.lounge)=>(await c.query('SELECT public.get_live_bookings_with_items($1) AS data',[lounge])).rows[0].data;
async function scenario(name,change,id,allow,{lounge=fixture.lounge,role='authenticated',code='42501'}={}){
 await c.query('RESET ROLE');await c.query('SAVEPOINT auth_case');
 try{await change();await actor(id,role);
  if(allow){const value=await read(lounge);assert.ok(Array.isArray(value));assert.ok(value.some(row=>row.id===booking));assert.ok(value.every(row=>row.lounge_id===lounge));}
  else await assert.rejects(read(lounge),error=>error.code===code);
  results.push({name,result:'PASS',expected:allow?'allowed':'denied'});
 }catch(error){error.message=name+': '+error.message;throw error;}
 finally{await c.query('ROLLBACK TO SAVEPOINT auth_case');await c.query('RELEASE SAVEPOINT auth_case');}
}
const booking=randomUUID(),otherLounge=randomUUID();
let applied=false;
try{
 const version=(await c.query('SHOW server_version')).rows[0].server_version;
 assert.match(version,/^17\.11/);
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 await c.query('BEGIN');await c.query("SET LOCAL lock_timeout='5s'; SET LOCAL statement_timeout='30s'");
 const before=await metadata();
 // Own rollback-only rows; never reset or remove any existing fixture data.
 await c.query('INSERT INTO public.lounges(id,name,owner_id) VALUES($1,$2,$3)',[otherLounge,'LOCAL AUTHORIZATION TEST',fixture.customer]);
 await c.query(`INSERT INTO public.bookings(id,lounge_id,room_id,user_id,date,start_time,end_time,room_price,total_price,status,payment_status)
 VALUES($1,$2,$3,$4,'2099-01-15','10:00','11:00',10,10,'in_progress','unpaid')`,[booking,fixture.lounge,fixture.room,fixture.customer]);
 await actor(fixture.cashier);
 await c.query('SELECT public.start_booking_session($1)',[booking]);
 await actor(fixture.owner);const authorizedBefore=await read();
 assert.ok(authorizedBefore.some(row=>row.id===booking));
 await c.query('RESET ROLE');await c.query('SAVEPOINT reproduce');
 let gapReproduced=null;
 if(!before.definition.includes('live_bookings_active_actor_guard_v1')){
  await c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[fixture.owner]);
  await actor(fixture.owner);gapReproduced=(await read()).some(row=>row.id===booking);
 }
 await c.query('ROLLBACK TO SAVEPOINT reproduce');await c.query('RELEASE SAVEPOINT reproduce');
 // Re-execution after --apply is useful, but must not claim a new reproduction.
 if(!before.definition.includes('live_bookings_active_actor_guard_v1'))assert.equal(gapReproduced,true);
 await c.query('RESET ROLE');await c.query(previewSql);
 const after=await metadata();
 const {definition:oldDefinition,acl:oldAcl,...oldMetadata}=before,{definition:newDefinition,acl:newAcl,...newMetadata}=after;
 assert.deepEqual(newMetadata,oldMetadata);
 assert.equal((await c.query("SELECT has_function_privilege('anon','public.get_live_bookings_with_items(uuid)','EXECUTE') allowed")).rows[0].allowed,false);
 for(const role of ['authenticated','service_role','supabase_auth_admin'])assert.equal((await c.query("SELECT has_function_privilege($1,'public.get_live_bookings_with_items(uuid)','EXECUTE') allowed",[role])).rows[0].allowed,true);
 assert.equal(newDefinition.slice(newDefinition.indexOf('  SELECT COALESCE(jsonb_agg(')),oldDefinition.slice(oldDefinition.indexOf('  SELECT COALESCE(jsonb_agg(')));
 await actor(fixture.owner);assert.deepEqual(await read(),authorizedBefore);
 await c.query('RESET ROLE');await c.query(previewSql);assert.equal((await metadata()).definition,newDefinition);
 const noop=async()=>{};
 await scenario('active owner',noop,fixture.owner,true);
 await scenario('active cashier with branch permission',noop,fixture.cashier,true);
 const permission=async(view,sessions)=>c.query("INSERT INTO public.staff_permissions(user_id,lounge_id,permission_key,is_enabled) VALUES($1,$2,'bookings.view',$3),($1,$2,'sessions_control',$4) ON CONFLICT(user_id,lounge_id,permission_key) DO UPDATE SET is_enabled=EXCLUDED.is_enabled",[fixture.cashier,fixture.lounge,view,sessions]);
 await scenario('bookings.view alone',()=>permission(true,false),fixture.cashier,true);
 await scenario('sessions_control alone',()=>permission(false,true),fixture.cashier,true);
 await scenario('authorized secondary-branch membership',()=>c.query('UPDATE public.profiles SET lounge_id=$1 WHERE id=$2',[otherLounge,fixture.cashier]),fixture.cashier,true);
 await scenario('active super admin',()=>c.query("UPDATE public.profiles SET role='super_admin' WHERE id=$1",[fixture.customer]),fixture.customer,true);
 await scenario('disabled super admin',()=>c.query("UPDATE public.profiles SET role='super_admin',is_active=false WHERE id=$1",[fixture.customer]),fixture.customer,false);
 await scenario('disabled owner',()=>c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[fixture.owner]),fixture.owner,false);
 await scenario('banned owner',()=>c.query('UPDATE public.profiles SET is_banned=true WHERE id=$1',[fixture.owner]),fixture.owner,false);
 await scenario('Auth-banned owner with active profile',()=>c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[fixture.owner]),fixture.owner,false);
 await scenario('Auth-banned cashier with active profile',()=>c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[fixture.cashier]),fixture.cashier,false);
 await scenario('Auth soft-deleted owner with active profile',()=>c.query('UPDATE auth.users SET deleted_at=now() WHERE id=$1',[fixture.owner]),fixture.owner,false);
 await scenario('unknown authenticated identity',noop,randomUUID(),false);
 await scenario('authenticated role without identity',noop,null,false,{code:'28000'});
 await scenario('anonymous role',noop,null,false,{role:'anon'});
 await scenario('service role without identity',noop,null,false,{role:'service_role',code:'28000'});
 await scenario('customer',noop,fixture.customer,false);
 await scenario('owner wrong branch',noop,fixture.owner,false,{lounge:otherLounge});
 await scenario('cashier wrong branch',noop,fixture.cashier,false,{lounge:otherLounge});
 await scenario('disabled cashier',()=>c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[fixture.cashier]),fixture.cashier,false);
 await scenario('banned cashier',()=>c.query('UPDATE public.profiles SET is_banned=true WHERE id=$1',[fixture.cashier]),fixture.cashier,false);
 await scenario('permission revoked with retained identity',()=>permission(false,false),fixture.cashier,false);
 await scenario('branch membership removed and no primary-branch authority',async()=>{
  await c.query('UPDATE public.profiles SET lounge_id=$1 WHERE id=$2',[otherLounge,fixture.cashier]);
  await c.query('DELETE FROM public.lounge_staff WHERE lounge_id=$1 AND user_id=$2',[fixture.lounge,fixture.cashier]);
 },fixture.cashier,false);
 await c.query('RESET ROLE');await c.query('ROLLBACK');
 assert.deepEqual(await metadata(),before);
 assert.equal((await c.query('SELECT count(*)::int n FROM public.bookings WHERE id=$1',[booking])).rows[0].n,0);
 if(options.includes('--apply')){await c.query(sql);applied=true;assert.equal((await metadata()).definition,newDefinition);}
 await writeFile(report,JSON.stringify({environment:'http://127.0.0.1:56821',postgres:version,migration,
  migrationSha256:hash(sql.replace(/\r\n/g,'\n')),preimageSha256:hash(oldDefinition),postimageSha256:hash(newDefinition),
  originalGapReproduced:gapReproduced,results,allowed:results.filter(row=>row.expected==='allowed').length,
  denied:results.filter(row=>row.expected==='denied').length,securityContextPreserved:true,
  anonymousExecuteDenied:true,establishedAuthenticatedBackendGrantsRetained:true,preimageAcl:oldAcl,postimageAcl:newAcl,
  responseProjectionAndAuthorizedResponseUnchanged:true,fixtureChangesRolledBack:true,idempotent:true,
  onlyReviewedMigrationApplied:applied,releaseGate:'HOLD',evidence:'Real isolated PostgreSQL with SET ROLE/JWT claims; not browser or hosted acceptance'},null,2)+'\n');
 console.log(JSON.stringify({postgres:version,tests:results.length,passed:results.length,applied,report}));
}catch(error){await c.query('ROLLBACK').catch(()=>{});console.error('Local live-read authorization test failed:',error.code??'',error.message);process.exitCode=1;}
finally{await c.end();}
