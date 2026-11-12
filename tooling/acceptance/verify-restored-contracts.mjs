import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
const {Client}=createRequire('D:/PlaySpotWork/backend/supabase/tests/runtime/package.json')('pg');
const root='//wsl.localhost/PlaySpotAcceptance20261030/opt/';
const load=async path=>JSON.parse((await readFile(path,'utf8')).replace(/^\uFEFF/,''));
const reports=[];
for(const [folder,port] of [['playspot-dev-clean-20261031',56822],['playspot-lab-p1-20261112',56922]]){
 const status=await load(`${root}${folder}/private/status.json`);
 const url=new URL(status.DB_URL); assert.equal(url.hostname,'127.0.0.1'); assert.equal(Number(url.port),port);
 const client=new Client({connectionString:status.DB_URL});await client.connect();
 try{
  await client.query('BEGIN READ ONLY');
  assert.equal((await client.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
  const functions=(await client.query(`SELECT p.oid::regprocedure::text signature, p.prosecdef security_definer, p.proacl::text grants, p.proconfig configuration, md5(pg_get_functiondef(p.oid)) definition_md5 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname IN ('get_lounge_bookings_page','get_all_bookings_admin','get_live_bookings_with_items') ORDER BY 1`)).rows;
  const money=(await client.query(`SELECT b.id,b.status,b.payment_status,b.total_price,(SELECT count(*) FROM payments p WHERE p.booking_id=b.id) payment_rows,(SELECT count(*) FROM private.booking_money_movements m WHERE m.booking_id=b.id) movement_rows,(SELECT sum(amount_minor) FROM private.booking_money_movements m WHERE m.booking_id=b.id) movement_minor,(SELECT count(*) FROM shift_payments s WHERE s.booking_id=b.id) shift_rows FROM bookings b WHERE id IN ('e1000000-0000-4000-8000-000000000004','e1000000-0000-4000-8000-000000000005') ORDER BY id`)).rows;
  for(const [index,amount] of [[0,'9000'],[1,'3000']]){assert.equal(money[index].payment_rows,'1');assert.equal(money[index].movement_rows,'1');assert.equal(money[index].movement_minor,amount);assert.equal(money[index].shift_rows,'1');}
  reports.push({folder,port,functions,money});await client.query('ROLLBACK');
 }finally{await client.end();}
}
assert.deepEqual(reports[0].functions,reports[1].functions,'Restored timer contracts must match source definitions, ACL, signature and security context');
const status=await load(`${root}playspot-lab-p1-20261112/private/status.json`);
assert.equal(status.API_URL,'http://127.0.0.1:56921');
const accounts=await load(`${root}playspot-lab-p1-20261112/private/lab-accounts.json`);
const denied=[];
for(const role of ['cashier','customer']){
 const account=accounts.find(a=>a.persona===role);assert.ok(account);
 const login=await fetch(status.API_URL+'/auth/v1/token?grant_type=password',{method:'POST',redirect:'error',headers:{apikey:status.ANON_KEY,'Content-Type':'application/json'},body:JSON.stringify({email:account.email,password:account.password}),signal:AbortSignal.timeout(10000)});
 assert.equal(login.ok,true);const session=await login.json();
 const response=await fetch(status.API_URL+'/rest/v1/rpc/get_lounge_bookings_page',{method:'POST',redirect:'error',headers:{apikey:status.ANON_KEY,Authorization:'Bearer '+session.access_token,'Content-Type':'application/json'},body:JSON.stringify({p_lounge_id:'b1000000-0000-4000-8000-000000000002',p_page:1,p_page_size:20}),signal:AbortSignal.timeout(10000)});
 const result=await response.json();assert.ok(!response.ok || (Array.isArray(result)&&result.length===0),'Unauthorized branch returned bookings');
 denied.push({role,http:response.status,code:result?.code??null,returnedNoBookings:true});
}
await writeFile('D:/PlaySpotReleaseDelivery/20261112/restored-contracts.json',JSON.stringify({reports,denied,passed:true},null,2));
console.log(JSON.stringify({matchingTimingContracts:reports[0].functions.length,ledgerReconciliation:'PASS both local stacks',denied}));
