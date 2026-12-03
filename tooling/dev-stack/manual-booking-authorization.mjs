// Exact installed synthetic stack. Case mutations always roll back; --apply
// installs ONLY the reviewed new function guard, never historical migrations.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {createHash,randomUUID} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
assert.ok(directory&&report&&(!mode||mode==='--apply'));
const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const s=await load('status.json'),a=await load('business-fixture.json'),b=await load('activity-client-input.json');
assert.equal(s.API_URL,'http://127.0.0.1:56821');
const u=new URL(s.DB_URL);assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const {Client}=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'))('pg');
const c=new Client({connectionString:s.DB_URL});await c.connect();
const migration='20261105160518_manual_booking_permission_contract.sql';
const sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const preview=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const signature='public.create_manual_booking_admin(uuid,uuid,date,time without time zone,integer,text,text,text,jsonb,boolean)';
const metadata=async()=> (await c.query(`SELECT p.oid::text,p.proowner::regrole::text owner,p.proacl::text acl,p.prosecdef,p.proconfig,pg_get_function_result(p.oid) result,pg_get_functiondef(p.oid) definition FROM pg_proc p WHERE p.oid=$1::regprocedure`,[signature])).rows[0];
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify({...(id?{sub:id}:{}),role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
async function grant(id,branch,key,enabled){await c.query(`INSERT INTO public.staff_permissions(user_id,lounge_id,permission_key,is_enabled) VALUES($1,$2,$3,$4) ON CONFLICT(user_id,lounge_id,permission_key) DO UPDATE SET is_enabled=EXCLUDED.is_enabled`,[id,branch,key,enabled]);}
let roomA,roomB,date;
async function create(branch=a.lounge,room=roomA,immediate=false){return (await c.query(`SELECT public.create_manual_booking_admin($1,$2,$3::date,'12:00',60,'LOCAL ROLLBACK ACCEPTANCE',NULL,'single','[]', $4) result`,[branch,room,date,immediate])).rows[0].result;}
const tests=[];
async function scenario(name,id,allowed,change=async()=>{},options={}){
 await c.query('RESET ROLE');await c.query('SAVEPOINT scenario');
 try{
  await change();await actor(id);let error,result;
  try{result=await create(options.branch,options.room,options.immediate);}catch(e){error=e;}
  if(allowed){
   assert.ifError(error);assert.equal(result.success,true);assert.ok(result.booking_id);
   assert.equal(result.booking.lounge_id,options.branch??a.lounge);
   assert.equal(result.booking.payment_status,'unpaid');assert.equal(Number(result.booking.total_price),100);
   await c.query('RESET ROLE');
   const ledger=(await c.query(`SELECT
    (SELECT count(*) FROM public.payments WHERE booking_id=$1) payments,
    (SELECT count(*) FROM private.booking_money_movements WHERE booking_id=$1) movements,
    (SELECT count(*) FROM public.shift_payments WHERE booking_id=$1) shift_entries`,[result.booking_id])).rows[0];
   assert.deepEqual(ledger,{payments:'0',movements:'0',shift_entries:'0'});
  }else{assert.ok(error,name+' must deny');assert.ok((options.codes??['42501','28000']).includes(error.code),error.code+': '+error.message);}
  tests.push({name,expected:allowed?'allowed, unpaid, no collection':'denied',result:'PASS'});
 }catch(e){e.message=name+': '+e.message;throw e;}
 finally{await c.query('ROLLBACK TO SAVEPOINT scenario');await c.query('RELEASE SAVEPOINT scenario');}
}
try {
 const version=(await c.query('SHOW server_version')).rows[0].server_version;assert.match(version,/^17\.11/);
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 roomA=randomUUID();
 roomB=b.room;assert.ok(roomB);
 date=(await c.query("SELECT ((now() AT TIME ZONE 'Africa/Cairo')::date+5)::text AS booking_date")).rows[0].booking_date;
 const before=await metadata();
 await c.query('BEGIN');await c.query(preview);const after=await metadata();
 await c.query("INSERT INTO public.rooms(id,lounge_id,name,name_ar,name_en,hourly_rate_single,hourly_rate_multi,is_active,is_available,status,device_type) VALUES($1,$2,'LOCAL MANUAL AUTH ROLLBACK','غرفة','Room',100,100,true,true,'available',NULL)",[roomA,a.lounge]);
 const suffix=x=>x.definition.slice(x.definition.indexOf('  IF p_duration_minutes IS NULL'));
 assert.equal(suffix(after),suffix(before),'Only authorization prefix may change');
 for(const key of ['oid','owner','acl','prosecdef','proconfig','result'])assert.deepEqual(after[key],before[key],key+' preserved');
 await c.query(preview);assert.deepEqual(await metadata(),after);tests.push({name:'idempotent migration; same identity, grants, security context, writer suffix',result:'PASS'});
 await scenario('owner home branch',a.owner,true);
 await scenario('owner starts canonical session without recording a collection',a.owner,true,undefined,{immediate:true});
 await scenario('owner secondary branch',a.owner,true,undefined,{branch:b.lounge,room:roomB});
 await scenario('cashier session permission alone cannot create',a.cashier,false,()=>grant(a.cashier,a.lounge,'bookings.manage',false));
 await scenario('cashier explicitly granted canonical manage',a.cashier,true,()=>grant(a.cashier,a.lounge,'bookings.manage',true));
 await scenario('cashier revoked canonical manage',a.cashier,false,()=>grant(a.cashier,a.lounge,'bookings.manage',false));
 await scenario('cashier secondary membership without grant',a.cashier,false,()=>grant(a.cashier,b.lounge,'bookings.manage',false),{branch:b.lounge,room:roomB});
 await scenario('foreign room cannot be submitted under authorized branch',a.owner,false,undefined,{room:roomB,codes:['55000']});
 await scenario('owner foreign branch',a.owner,false,undefined,{branch:randomUUID()});
 await scenario('customer',a.customer,false);
 await scenario('customer forged grant without membership',a.customer,false,()=>grant(a.customer,a.lounge,'bookings.manage',true));
 await scenario('missing identity',null,false);
 await scenario('inactive owner',a.owner,false,()=>c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[a.owner]));
 await scenario('banned cashier with grant',a.cashier,false,async()=>{await grant(a.cashier,a.lounge,'bookings.manage',true);await c.query('UPDATE public.profiles SET is_banned=true WHERE id=$1',[a.cashier]);});
 await scenario('Auth banned owner retained JWT',a.owner,false,()=>c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[a.owner]));
 await scenario('Auth deleted owner retained JWT',a.owner,false,()=>c.query('UPDATE auth.users SET deleted_at=now() WHERE id=$1',[a.owner]));
 await scenario('legacy create alone cannot bypass existing canonical walk-in trigger',a.cashier,false,async()=>{
  await c.query("INSERT INTO public.app_permissions(key,name_ar,name_en,category,default_owner,default_cashier) VALUES('bookings_create','Synthetic legacy create','Synthetic legacy create','bookings',false,false) ON CONFLICT(key) DO NOTHING");
  await grant(a.cashier,a.lounge,'bookings.manage',false);await grant(a.cashier,a.lounge,'bookings_create',true);
 });
 await scenario('legacy client with canonical manage remains supported',a.cashier,true,()=>grant(a.cashier,a.lounge,'bookings.manage',true));
 for(const [name,holder] of [['own customer checkout hold',a.owner],['other customer checkout hold',a.customer]]){
  await scenario(name+' still blocks a manual walk-in',a.owner,false,async()=>{
   await actor(holder);
   const hold=(await c.query("SELECT public.acquire_booking_hold(ARRAY[$1::uuid],$2::date+time '12:00',$2::date+time '13:00',10) result",[roomA,date])).rows[0].result;
   assert.equal(hold.success,true);
  },{codes:['23P01']});
 }
 await c.query('RESET ROLE');await c.query('ROLLBACK');assert.deepEqual(await metadata(),before);
 if(mode==='--apply'){await c.query(sql);assert.deepEqual(await metadata(),after);}
 await writeFile(report,JSON.stringify({environment:s.API_URL,postgres:version,migration,migrationSha256:createHash('sha256').update(sql).digest('hex'),tests,fixturesRolledBack:true,onlyReviewedChangeApplied:mode==='--apply',evidence:'Real isolated PostgreSQL role/JWT and ledgers; not browser or hosted acceptance',releaseGate:'HOLD'},null,2)+'\n',{flag:'wx'});
 console.log(JSON.stringify({passed:tests.length,applied:mode==='--apply',report}));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Local manual booking test failed:',e.code??'',e.message);process.exitCode=1;}
finally{await c.end();}
