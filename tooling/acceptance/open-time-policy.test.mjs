import assert from 'node:assert/strict';
import{readFile,writeFile}from'node:fs/promises';
import{createRequire}from'node:module';
const{Client}=createRequire('D:/PlaySpotWork/backend/supabase/tests/runtime/package.json')('pg');
const results=[];
for(const cycle of [1,2]){
 const root=`//wsl.localhost/PlaySpotAcceptance20261030/opt/playspot-full-rc-20261112-${cycle}/private/`;
 const load=async p=>JSON.parse((await readFile(root+p,'utf8')).replace(/^\uFEFF/,''));
 const status=await load('status.json');const url=new URL(status.DB_URL);assert.equal(url.hostname,'127.0.0.1');assert.equal(Number(url.port),cycle===1?57022:57122);
 const accounts=await load('lab-accounts.json');const owner=accounts.find(a=>a.persona==='owner');
 const db=new Client({connectionString:status.DB_URL});await db.connect();
 try{
  const foreign=(await db.query('SELECT id FROM lounges WHERE owner_id<>$1 AND status<>$2 ORDER BY id LIMIT 1',[owner.id,'deleted'])).rows[0].id;
  for(const scenario of [{name:'owner A',persona:'owner',ok:true},{name:'owner B',persona:'owner',branch:'b1000000-0000-4000-8000-000000000002',ok:true},{name:'anonymous',persona:null,code:'28000'},{name:'customer',persona:'customer',code:'42501'},{name:'staff',persona:'staff',code:'42501'},{name:'foreign owner',persona:'owner',branch:foreign,code:'42501'},{name:'disabled owner',persona:'owner',disabled:true,code:'42501'},{name:'invalid bounds',persona:'owner',invalid:true,code:'22023'}]){
   await db.query('BEGIN');let value,error;
   try{
    if(scenario.disabled)await db.query('UPDATE profiles SET is_active=false WHERE id=$1',[owner.id]);
    const account=accounts.find(a=>a.persona===scenario.persona);
    await db.query(scenario.persona?'SET LOCAL ROLE authenticated':'SET LOCAL ROLE anon');
    await db.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[account?.id??'',JSON.stringify(account?{sub:account.id,role:'authenticated'}:{role:'anon'})]);
    try{value=(await db.query('SELECT public.update_lounge_open_time_policy($1,true,15,30,$2) result',[scenario.branch??'b1000000-0000-4000-8000-000000000001',scenario.invalid?15:360])).rows[0].result;}catch(e){error=e;}
   }finally{await db.query('ROLLBACK');}
   if(scenario.ok){assert.equal(error,undefined,scenario.name);assert.equal(value.success,true);}
   else assert.equal(error?.code,scenario.code,scenario.name);
   results.push({cycle,case:scenario.name,passed:true,code:error?.code??'success'});
  }
 }finally{await db.end();}
}
await writeFile('D:/PlaySpotReleaseDelivery/20261112/full-stack/open-policy-tests.json',JSON.stringify(results,null,2));
console.log(JSON.stringify({passed:results.length,results}));
