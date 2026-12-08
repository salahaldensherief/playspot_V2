// Explicit synthetic-owner setup, only the NEW full-service cycle2 Lab.
// Does not change prices, existing snapshots, numeric policy, or other stacks.
import assert from 'node:assert/strict';
import{readFile,writeFile}from'node:fs/promises';
import{createRequire}from'node:module';
const{Client}=createRequire('D:/PlaySpotWork/backend/supabase/tests/runtime/package.json')('pg');
const root='//wsl.localhost/PlaySpotAcceptance20261030/opt/playspot-full-rc-20261112-2/private/';
const load=async p=>JSON.parse((await readFile(root+p,'utf8')).replace(/^\uFEFF/,''));
const status=await load('status.json');assert.equal(status.API_URL,'http://127.0.0.1:57121');
const url=new URL(status.DB_URL);assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'57122');
const db=new Client({connectionString:status.DB_URL});await db.connect();
try{
 assert.equal((await db.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 const query="SELECT id,allow_open_time_sessions,open_time_rounding_minutes,open_time_minimum_minutes,open_time_max_minutes FROM lounges WHERE id='b1000000-0000-4000-8000-000000000001'";
 const before=(await db.query(query)).rows[0];assert.ok(before);
 const checkpoint='D:/PlaySpotReleaseDelivery/20261112/full-stack/open-policy-before.json';
 try {await writeFile(checkpoint,JSON.stringify(before,null,2),{flag:'wx'});} catch(error) {
   if(error.code!=='EEXIST')throw error;
   assert.deepEqual(JSON.parse(await readFile(checkpoint,'utf8')),before,'Policy changed since checkpoint; preserve and review');
 }
 const account=(await load('lab-accounts.json')).find(a=>a.persona==='owner');
 let response=await fetch(status.API_URL+'/auth/v1/token?grant_type=password',{method:'POST',headers:{apikey:status.ANON_KEY,'Content-Type':'application/json'},body:JSON.stringify({email:account.email,password:account.password}),redirect:'error'});assert.equal(response.ok,true);const session=await response.json();
 response=await fetch(status.API_URL+'/rest/v1/rpc/update_lounge_open_time_policy',{method:'POST',headers:{apikey:status.ANON_KEY,Authorization:'Bearer '+session.access_token,'Content-Type':'application/json'},body:JSON.stringify({p_lounge_id:before.id,p_enabled:true,p_rounding_minutes:before.open_time_rounding_minutes,p_minimum_minutes:before.open_time_minimum_minutes,p_max_minutes:before.open_time_max_minutes}),redirect:'error'});if(!response.ok){const error=await response.json();throw Error('Owner policy RPC rejected: HTTP '+response.status+' '+error.code+' '+error.message);}
 const after=(await db.query(query)).rows[0];assert.equal(after.allow_open_time_sessions,true);
 assert.deepEqual({...after,allow_open_time_sessions:before.allow_open_time_sessions},before);
 await writeFile('D:/PlaySpotReleaseDelivery/20261112/full-stack/open-policy-owner-setup.json',JSON.stringify({syntheticOnly:true,environment:status.API_URL,ownerId:account.id,before,after},null,2));
 console.log('Synthetic owner enabled Open Time through the existing authorized RPC; numerical policy unchanged.');
}finally{await db.end();}
