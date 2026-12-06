import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
const {Client}=createRequire('D:/PlaySpotWork/backend/supabase/tests/runtime/package.json')('pg');
const reports=[];
const load=async path=>JSON.parse((await readFile(path,'utf8')).replace(/^\uFEFF/,''));
for(const cycle of [1,2]){
 const root=`//wsl.localhost/PlaySpotAcceptance20261030/opt/playspot-full-rc-20261112-${cycle}/private/`;
 const status=await load(root+'status.json'); const port=cycle===1?57021:57121;
 assert.equal(status.API_URL,`http://127.0.0.1:${port}`);
 const url=new URL(status.DB_URL);assert.equal(url.hostname,'127.0.0.1');assert.equal(Number(url.port),port+1);
 const db=new Client({connectionString:status.DB_URL});await db.connect();
 try{
  await db.query('BEGIN READ ONLY');
  const sentinel=(await db.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0];assert.equal(sentinel.ok,true);
  const fks=(await db.query(`SELECT con.oid,con.conrelid::regclass::text src,con.confrelid::regclass::text dst,con.convalidated,con.conname,
   (SELECT array_agg(a.attname::text ORDER BY k.ord) FROM unnest(con.conkey) WITH ORDINALITY k(num,ord) JOIN pg_attribute a ON a.attrelid=con.conrelid AND a.attnum=k.num) scol,
   (SELECT array_agg(a.attname::text ORDER BY k.ord) FROM unnest(con.confkey) WITH ORDINALITY k(num,ord) JOIN pg_attribute a ON a.attrelid=con.confrelid AND a.attnum=k.num) dcol FROM pg_constraint con WHERE contype='f'`)).rows;
  const ident=s=>`"${s.replaceAll('"','""')}"`;
  for(const fk of fks){assert.equal(fk.convalidated,true);const join=fk.scol.map((c,i)=>`s.${ident(c)}=d.${ident(fk.dcol[i])}`).join(' AND ');const present=fk.scol.map(c=>`s.${ident(c)} IS NOT NULL`).join(' AND ');const n=(await db.query(`SELECT count(*) n FROM ${fk.src} s WHERE ${present} AND NOT EXISTS(SELECT 1 FROM ${fk.dst} d WHERE ${join})`)).rows[0];assert.equal(n.n,'0',fk.conname);}
  const invariants=(await db.query(`SELECT
   (SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal AND tgenabled<>'O') disabled_triggers,
   (SELECT count(*) FROM (SELECT p.id FROM payments p JOIN private.booking_money_movements m ON m.payment_id=p.id GROUP BY p.id,p.amount HAVING round(p.amount*100)::bigint<>sum(m.amount_minor)) x) payment_mismatch,
   (SELECT count(*) FROM private.booking_money_movements m JOIN shift_payments s ON s.id=m.shift_payment_id WHERE m.movement_type='collection' AND round(s.amount*100)::bigint<>m.amount_minor) shift_mismatch,
   (SELECT count(*) FROM rooms r WHERE r.lounge_id='b1000000-0000-4000-8000-000000000001' AND r.status='occupied' AND NOT EXISTS(SELECT 1 FROM bookings b WHERE b.room_id=r.id AND b.status='in_progress')) occupied_without_active,
   (SELECT relrowsecurity FROM pg_class WHERE oid='public.bookings'::regclass) booking_rls,
   EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='bookings') booking_published`)).rows[0];
  for(const key of ['disabled_triggers','payment_mismatch','shift_mismatch']) assert.equal(invariants[key],'0',key);
  assert.equal(invariants.booking_rls,true);assert.equal(invariants.booking_published,true);
  const contracts=(await db.query(`SELECT p.oid::regprocedure::text signature,p.prosecdef,p.proacl::text acl,md5(pg_get_functiondef(p.oid)) body_md5 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname IN ('get_lounge_bookings_page','get_all_bookings_admin','get_live_bookings_with_items') ORDER BY 1`)).rows;
  const latest=(await db.query("SELECT id,status,payment_status,total_price,start_time FROM bookings WHERE room_id='c1000000-0000-4000-8000-000000000003' ORDER BY created_at DESC LIMIT 4")).rows;
  const publicRead=await fetch(status.API_URL+'/rest/v1/bookings?select=id&limit=1',{headers:{apikey:status.ANON_KEY},redirect:'error',signal:AbortSignal.timeout(10000)});
  const publicRows=await publicRead.json();assert.ok((publicRead.ok&&Array.isArray(publicRows)&&publicRows.length===0)||[401,403].includes(publicRead.status),'Anonymous booking exposure');
  const accounts=await load(root+'lab-accounts.json');const denials=[];
  for(const persona of ['cashier','customer']){
   const account=accounts.find(a=>a.persona===persona);
   const r=await fetch(status.API_URL+'/auth/v1/token?grant_type=password',{method:'POST',headers:{apikey:status.ANON_KEY,'Content-Type':'application/json'},body:JSON.stringify({email:account.email,password:account.password}),redirect:'error',signal:AbortSignal.timeout(10000)});assert.equal(r.ok,true);const auth=await r.json();
   const denied=await fetch(status.API_URL+'/rest/v1/rpc/get_lounge_bookings_page',{method:'POST',headers:{apikey:status.ANON_KEY,Authorization:'Bearer '+auth.access_token,'Content-Type':'application/json'},body:JSON.stringify({p_lounge_id:'b1000000-0000-4000-8000-000000000002',p_page:1,p_page_size:20}),redirect:'error',signal:AbortSignal.timeout(10000)});const error=await denied.json();assert.equal(denied.status,403);assert.equal(error.code,'42501');denials.push({persona,status:403,code:'42501'});
  }
  reports.push({cycle,api:status.API_URL,foreignKeys:fks.length,invariants,contracts,latest,anonymousBookingsDenied:true,denials});
  await db.query('ROLLBACK');
 }finally{await db.end();}
}
assert.deepEqual(reports[0].contracts,reports[1].contracts);
const evidencePath=`D:/PlaySpotReleaseDelivery/20261112/full-stack/integrity-${new Date().toISOString().replaceAll(':','-')}.json`;
await writeFile(evidencePath,JSON.stringify(reports,null,2),{flag:'wx'});
console.log(JSON.stringify(reports.map(({cycle,foreignKeys,invariants,anonymousBookingsDenied,denials,latest})=>({cycle,foreignKeys,invariants,anonymousBookingsDenied,denials,latest}))));
