import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID,createHash} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
assert.ok(['--preview','--apply-local','--verify-api'].includes(mode));
const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const s=await load('status.json'),f=await load('business-fixture.json'),accounts=await load('accounts.json');
assert.equal(s.API_URL,'http://127.0.0.1:56821');
const u=new URL(s.DB_URL);assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const {Client}=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'))('pg');
const c=new Client({connectionString:s.DB_URL});await c.connect();const checks=[];
try{
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');
 const lounge=(await c.query('SELECT id FROM public.lounges WHERE owner_id=$1 ORDER BY id LIMIT 1',[f.owner])).rows[0].id;
 if(mode==='--verify-api'){
  const tokens={};
  for(const role of ['owner','customer']){
   const a=accounts.find(x=>x.persona===role);
   const r=await fetch(s.API_URL+'/auth/v1/token?grant_type=password',{method:'POST',headers:{apikey:s.ANON_KEY,'Content-Type':'application/json'},body:JSON.stringify({email:a.email,password:a.password}),redirect:'error'});
   assert.equal(r.status,200);tokens[role]=(await r.json()).access_token;
  }
  const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1sAAAAASUVORK5CYII=','base64');
  const path=`${lounge}/${randomUUID()}.png`;
  const upload=async(token,name,type='image/png')=>fetch(s.API_URL+'/storage/v1/object/room-assets/'+name,{method:'POST',headers:{apikey:s.ANON_KEY,Authorization:'Bearer '+token,'Content-Type':type},body:png,redirect:'error'});
  for(const [name,token,p,ok] of [['owner',tokens.owner,path,true],['customer',tokens.customer,`${lounge}/${randomUUID()}.png`,false],['anonymous',s.ANON_KEY,`${lounge}/${randomUUID()}.png`,false],['foreign lounge',tokens.owner,`${randomUUID()}/${randomUUID()}.png`,false],['invalid path',tokens.owner,`other/${randomUUID()}.png`,false]]){
   const r=await upload(token,p);assert.equal(r.ok,ok,`${name}: ${r.status}`);await r.arrayBuffer();checks.push(`${name} upload ${ok?'permitted':'denied'}`);
  }
  const read=await fetch(s.API_URL+'/storage/v1/object/public/room-assets/'+path,{redirect:'error'});assert.equal(read.status,200);assert.deepEqual(Buffer.from(await read.arrayBuffer()),png);checks.push('public synthetic room image read');
  const duplicate=await upload(tokens.owner,path);assert.equal(duplicate.ok,false);await duplicate.arrayBuffer();checks.push('overwrite denied');
 }else{
  const sql=await readFile(new URL('prepare-room-media.sql',import.meta.url),'utf8');
  await c.query('BEGIN');await c.query("SET LOCAL lock_timeout='5s'");await c.query(sql);
  const receiptBefore=(await c.query("SELECT count(*) n FROM pg_policies WHERE schemaname='storage' AND policyname LIKE 'playspot_local_receipt_%'")).rows[0].n;assert.equal(receiptBefore,'3');
  const path=`${lounge}/${randomUUID()}.png`;
  const allowed=async actor=>{
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor,JSON.stringify({sub:actor,role:'authenticated'})]);
   await c.query('SET LOCAL ROLE authenticated');
   try{return (await c.query('SELECT private.local_can_upload_room_media($1) ok',[path])).rows[0].ok;}finally{await c.query('RESET ROLE');}
  };
  assert.equal(await allowed(f.owner),true);checks.push('active owner permitted');
  assert.equal(await allowed(f.customer),false);checks.push('customer denied');
  await c.query('SAVEPOINT actor_status');await c.query('UPDATE public.profiles SET is_active=false WHERE id=$1',[f.owner]);assert.equal(await allowed(f.owner),false);await c.query('ROLLBACK TO actor_status');checks.push('inactive owner denied');
  await c.query('UPDATE public.profiles SET is_banned=true WHERE id=$1',[f.owner]);assert.equal(await allowed(f.owner),false);await c.query('ROLLBACK TO actor_status');checks.push('profile-banned owner denied');
  await c.query("UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1",[f.owner]);assert.equal(await allowed(f.owner),false);await c.query('ROLLBACK TO actor_status');checks.push('live Auth-banned owner denied');
  assert.equal(receiptBefore,'3');checks.push('three private receipt policies preserved');
  await c.query(mode==='--apply-local'?'COMMIT':'ROLLBACK');
  checks.push(mode==='--apply-local'?'new room media fixture applied':'fixture and actor mutations rolled back');
 }
 await writeFile(report,JSON.stringify({environment:s.API_URL,mode,checks,sourceSha256:createHash('sha256').update(await readFile(new URL('prepare-room-media.sql',import.meta.url))).digest('hex'),limitation:'Synthetic local room media fixture; no hosted compatibility claim',releaseGate:'HOLD'},null,2)+'\n',{flag:'wx'});
 console.log(`${checks.length} room-media checks passed (${mode}).`);
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Room-media check failed:',e.code??'',e.message);process.exitCode=1;}finally{await c.end();}
