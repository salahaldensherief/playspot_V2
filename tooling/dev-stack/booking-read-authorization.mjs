// Existing synthetic local stack only. Fixture mutations always roll back.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID,createHash} from 'node:crypto';
const [directory,report,...options]=process.argv.slice(2);
if(!directory||!report||options.some(x=>x!=='--apply'))throw Error('Usage: booking-read-authorization.mjs PRIVATE_DIRECTORY REPORT_JSON [--apply]');
const {Client}=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'))('pg');
const load=async name=>JSON.parse(await readFile(resolve(directory,name),'utf8'));
const status=await load('status.json'),a=await load('business-fixture.json'),b=await load('activity-client-input.json');
assert.equal(status.API_URL,'http://127.0.0.1:56821');
const url=new URL(status.DB_URL);assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');assert.equal(url.protocol,'postgresql:');
const migration='20261103143500_booking_read_branch_authorization.sql';
const sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const preview=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const hash=x=>createHash('sha256').update(x).digest('hex');
const c=new Client({connectionString:status.DB_URL});await c.connect();
const names=['public.get_all_bookings_admin(uuid,text,integer,integer,text,text,date)','public.get_lounge_bookings_page(uuid,integer,integer)'];
const metadata=async()=> (await c.query(`SELECT p.oid::text,p.oid::regprocedure::text signature,pg_get_functiondef(p.oid) definition,
 p.proowner::regrole::text owner,p.proacl::text acl,p.prosecdef,p.proconfig,pg_get_function_result(p.oid) result
 FROM pg_proc p WHERE p.oid=ANY($1::regprocedure[]) ORDER BY p.proname`,[names])).rows;
const read=async lounge=>Promise.all([
 c.query('SELECT public.get_all_bookings_admin($1) data',[lounge]).then(x=>x.rows[0].data),
 c.query('SELECT public.get_lounge_bookings_page($1) data',[lounge]).then(x=>x.rows[0].data),
]);
async function actor(id,role='authenticated'){
 await c.query('RESET ROLE');
 await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify(id?{sub:id,role}:{role})]);
 assert.ok(['authenticated','anon','service_role'].includes(role));await c.query('SET LOCAL ROLE '+role);
}
async function permission(id,lounge,enabled){
 await c.query(`INSERT INTO public.staff_permissions(user_id,lounge_id,permission_key,is_enabled)
 VALUES($1,$2,'bookings.view',$3) ON CONFLICT(user_id,lounge_id,permission_key)
 DO UPDATE SET is_enabled=EXCLUDED.is_enabled`,[id,lounge,enabled]);
}
const results=[];
async function scenario(name,id,allow,change=async()=>{},{lounge=a.lounge,role='authenticated'}={}){
 await c.query('RESET ROLE');await c.query('SAVEPOINT read_case');
 try{
  await change();await actor(id,role);
  // Separate savepoints: a denied statement aborts only its own probe.
  for(let i=0;i<2;i++){
   await c.query('SAVEPOINT rpc_case');
   const query=i===0?'SELECT public.get_all_bookings_admin($1) data':'SELECT public.get_lounge_bookings_page($1) data';
   if(allow){const value=(await c.query(query,[lounge])).rows[0].data;assert.notEqual(value,null);}
   else await assert.rejects(c.query(query,[lounge]),e=>['42501','28000'].includes(e.code));
   await c.query('ROLLBACK TO SAVEPOINT rpc_case');await c.query('RELEASE SAVEPOINT rpc_case');
  }
  results.push({name,result:'PASS',expected:allow?'allowed':'denied',rpcs:2});
 }catch(e){e.message=name+': '+e.message;throw e;}
 finally{await c.query('ROLLBACK TO SAVEPOINT read_case');await c.query('RELEASE SAVEPOINT read_case');}
}
let applied=false;
try{
 const version=(await c.query('SHOW server_version')).rows[0].server_version;assert.match(version,/^17\.11/);
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 const before=await metadata();assert.equal(before.length,2);
 await c.query('BEGIN');await c.query("SET LOCAL lock_timeout='5s'; SET LOCAL statement_timeout='30s'");
 await actor(a.owner);const originalA=await read(a.lounge);
 await c.query('RESET ROLE');
 // Record the exact pre-fix mismatch; a B membership is NOT a bookings.view grant.
 await actor(a.cashier);
 const bPermission=(await c.query("SELECT public.has_lounge_permission($1,'bookings.view') allowed",[b.lounge])).rows[0].allowed;
 await c.query('SAVEPOINT gap');let reproduced=null;
 if(!before[0].definition.includes('booking_read_branch_guard_v1')){
  const page=(await c.query('SELECT public.get_lounge_bookings_page($1) data',[b.lounge])).rows[0].data;
  reproduced=bPermission===false&&JSON.stringify(page).includes('user_phone');assert.equal(reproduced,true);
 }
 await c.query('ROLLBACK TO SAVEPOINT gap');await c.query('RELEASE SAVEPOINT gap');
 await c.query('RESET ROLE');await c.query(preview);
 const after=await metadata();
 for(let i=0;i<2;i++){
  const {definition:old,acl:oldAcl,...oldMeta}=before[i],{definition:changed,acl:newAcl,...newMeta}=after[i];
  assert.deepEqual(newMeta,oldMeta);assert.ok(changed.includes('booking_read_branch_guard_v1'));
  const marker=i===0?'  SELECT COALESCE(jsonb_agg(':'  v_offset :=';
  // The guard patch must leave the full query/projection unchanged.
  assert.ok(old.includes(marker));assert.equal(changed.slice(changed.indexOf(marker)),old.slice(old.indexOf(marker)));
  assert.equal((await c.query("SELECT has_function_privilege('anon',$1,'EXECUTE') allowed",[names[i]])).rows[0].allowed,false);
  assert.equal((await c.query("SELECT has_function_privilege('authenticated',$1,'EXECUTE') allowed",[names[i]])).rows[0].allowed,true);
 }
 await actor(a.owner);assert.deepEqual(await read(a.lounge),originalA);
 await c.query('RESET ROLE');await c.query(preview);assert.deepEqual(await metadata(),after);
 await scenario('owner primary branch',a.owner,true);
 await scenario('owner secondary owned branch',a.owner,true,undefined,{lounge:b.lounge});
 await scenario('cashier explicitly granted read',a.cashier,true,()=>permission(a.cashier,a.lounge,true));
 await scenario('secondary branch cashier explicitly granted read',a.cashier,true,()=>permission(a.cashier,b.lounge,true),{lounge:b.lounge});
 await scenario('cashier read revoked with retained identity',a.cashier,false,()=>permission(a.cashier,a.lounge,false));
 await scenario('secondary membership alone without read permission',a.cashier,false,()=>permission(a.cashier,b.lounge,false),{lounge:b.lounge});
 await scenario('inactive owner',a.owner,false,()=>c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[a.owner]));
 await scenario('banned owner',a.owner,false,()=>c.query('UPDATE public.profiles SET is_banned=true WHERE id=$1',[a.owner]));
 await scenario('Auth banned owner retained JWT',a.owner,false,()=>c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[a.owner]));
 await scenario('Auth deleted owner retained JWT',a.owner,false,()=>c.query('UPDATE auth.users SET deleted_at=now() WHERE id=$1',[a.owner]));
 await scenario('inactive cashier',a.cashier,false,()=>c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[a.cashier]));
 await scenario('Auth banned cashier',a.cashier,false,()=>c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[a.cashier]));
 await scenario('customer',a.customer,false);
 await scenario('customer forged read override without membership',a.customer,false,()=>permission(a.customer,a.lounge,true));
 await scenario('unknown identity',randomUUID(),false);
 await scenario('authenticated role without identity',null,false);
 await scenario('anonymous role',null,false,undefined,{role:'anon'});
 await scenario('service role without identity',null,false,undefined,{role:'service_role'});
 await scenario('owner foreign branch',a.owner,false,undefined,{lounge:randomUUID()});
 await scenario('cashier foreign branch',a.cashier,false,undefined,{lounge:randomUUID()});
 await scenario('active super admin',a.customer,true,()=>c.query("UPDATE public.profiles SET role='super_admin' WHERE id=$1",[a.customer]));
 await scenario('disabled super admin',a.customer,false,()=>c.query("UPDATE public.profiles SET role='super_admin',is_active=false WHERE id=$1",[a.customer]));
 await c.query('RESET ROLE');await c.query('SAVEPOINT canonical_preimage');
 const historical=await readFile(new URL('../../supabase/migrations/20261021120000_live_session_read_contract.sql',import.meta.url),'utf8');
 const canonical=historical.replace(/\r\n/g,'\n').match(/CREATE OR REPLACE FUNCTION public\.get_all_bookings_admin\([\s\S]*?\$function\$;/)?.[0];
 assert.ok(canonical);await c.query(canonical);
 const canonicalBefore=(await metadata())[0].definition;await c.query(preview);
 const canonicalAfter=(await metadata())[0].definition;
 const projection='  SELECT COALESCE(jsonb_agg(';
 assert.equal(canonicalAfter.slice(canonicalAfter.indexOf(projection)),canonicalBefore.slice(canonicalBefore.indexOf(projection)));
 await scenario('canonical source variant revoked cashier',a.cashier,false,()=>permission(a.cashier,b.lounge,false),{lounge:b.lounge});
 // Historical projection expects different timestamp column types. Do not replay
 // it or alter the fixture schema to disguise compatibility; only guard denial
 // and unchanged projection are verified for that alternate preimage.
 await c.query('RESET ROLE');await c.query(preview);assert.equal((await metadata())[0].definition,canonicalAfter);
 await c.query('ROLLBACK TO SAVEPOINT canonical_preimage');await c.query('RELEASE SAVEPOINT canonical_preimage');
 assert.deepEqual(await metadata(),after);
 await c.query('RESET ROLE');await c.query('ROLLBACK');assert.deepEqual(await metadata(),before);
 if(options.includes('--apply')){await c.query(sql);applied=true;assert.deepEqual(await metadata(),after);}
 await writeFile(report,JSON.stringify({environment:status.API_URL,postgres:version,migration,migrationSha256:hash(sql),
  originalMismatchReproduced:reproduced,originalCashierSecondaryBranchReadPermission:bPermission,
  results,assertedRpcCases:results.length*2,securityContextAndProjectionPreserved:true,fixturesRolledBack:true,
  idempotent:true,onlyReviewedMigrationApplied:applied,releaseGate:'HOLD',
  alternateHistoricalProjectionRuntime:'Not accepted: existing timestamp/time mismatch (42846); guard denial and projection preservation tested only',
  evidence:'Real isolated PostgreSQL SET ROLE/JWT; not browser or hosted acceptance'},null,2)+'\n');
 console.log(JSON.stringify({tests:results.length,rpcCases:results.length*2,passed:results.length,applied,report}));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Local booking-read test failed:',e.code??'',e.message);process.exitCode=1;}
finally{await c.end();}
