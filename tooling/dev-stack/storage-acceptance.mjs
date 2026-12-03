// Real local Storage/Auth/PostgREST authorization; no hosted traffic or money.
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {randomBytes} from 'node:crypto';
import {resolve} from 'node:path';
import assert from 'node:assert/strict';
const require=createRequire(new URL('../../supabase/tests/runtime/package.json',import.meta.url));const {Client}=require('pg');
const [directory,report]=process.argv.slice(2),load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const status=await load('status.json'),accounts=await load('accounts.json'),fixture=await load('business-fixture.json'),journey=await load('journey-state.json');
const base='http://127.0.0.1:56821';assert.equal(status.API_URL,base);const dbUrl=new URL(status.DB_URL);assert.equal(dbUrl.hostname,'127.0.0.1');assert.equal(dbUrl.port,'56822');
const c=new Client({connectionString:status.DB_URL});await c.connect();let stage='setup',state;const tokens={},checks=[];
const save=()=>writeFile(resolve(directory,'storage-state.json'),JSON.stringify(state,null,2),{mode:0o600});
async function request(path,token,body,{method='POST',raw=false,headers={}}={}){
 const response=await fetch(base+path,{method,redirect:'error',headers:{apikey:status.ANON_KEY,...(token?{Authorization:'Bearer '+token}:{}),'Content-Type':raw?'image/png':'application/json',...headers},body:body===undefined?undefined:raw?body:JSON.stringify(body),signal:AbortSignal.timeout(20000)});return response;
}
async function json(path,token,body){const r=await request(path,token,body);const b=await r.json();if(!r.ok)throw new Error('Local request rejected at '+stage+': HTTP '+r.status+' '+(b.code??b.error??'')+' '+(b.message??''));return b;}
const rpc=(actor,name,body)=>json('/rest/v1/rpc/'+name,tokens[actor],body);
async function denied(promise){const r=await promise;await r.arrayBuffer();assert.ok(r.status>=400&&r.status<500,'Expected authorization/input rejection, got '+r.status);}
const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=','base64');
try{
 try{state=await load('storage-state.json');}catch(e){if(e.code!=='ENOENT')throw e;state={};}
 for(const account of accounts){const result=await json('/auth/v1/token?grant_type=password',status.ANON_KEY,{email:account.email,password:account.password});tokens[account.persona]=result.access_token;}
 if(!state.outsider){const password=randomBytes(24).toString('base64url'),email='playspot.storage.other.20261031@example.invalid';const user=await json('/auth/v1/admin/users',status.SERVICE_ROLE_KEY,{email,password,email_confirm:true,user_metadata:{full_name:'LOCAL SYNTHETIC unrelated customer'}});state.outsider={id:user.id,email,password};await save();}
 tokens.outsider=(await json('/auth/v1/token?grant_type=password',status.ANON_KEY,{email:state.outsider.email,password:state.outsider.password})).access_token;
 if(!state.shift){state.shift=await rpc('cashier','open_lounge_shift',{p_lounge_id:fixture.lounge,p_starting_cash:0,p_notes:'LOCAL SYNTHETIC receipt acceptance; no collections'});await save();}
 if(!state.booking){
  stage='synthetic manual-transfer booking';
  const start=new Date(Math.ceil((Date.now()+86400000)/60000)*60000),end=new Date(start.getTime()+3600000);
  const local=d=>new Intl.DateTimeFormat('sv-SE',{timeZone:'Africa/Cairo',year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit',second:'2-digit',hour12:false}).format(d).replace(' ','T');
  if(!state.hold){state.hold=await rpc('customer','acquire_booking_hold',{p_room_ids:[fixture.room],p_start_at:local(start),p_end_at:local(end),p_hold_minutes:10});await save();}
  state.booking=await rpc('customer','create_my_booking_checkout',{p_hold_token:state.hold.hold_token,p_room_requests:[{room_id:fixture.room,play_mode:'single',extra_controllers:0}],p_extra_items:[],p_voucher_code:null,p_payment_method:'manual_transfer',p_sender_wallet_phone:'01000000000',p_receipt_url:null});await save();
 }
 const booking=state.booking.primary_booking_id,path=fixture.customer+'/'+booking+'/receipt.png';assert.ok(booking);
 const financial=async()=> (await c.query(`SELECT b.payment_status,
  (SELECT coalesce(jsonb_agg(to_jsonb(p)-'updated_at'),'[]'::jsonb) FROM public.payments p WHERE p.booking_id=b.id) payments,
  (SELECT count(*)::int FROM private.booking_money_movements WHERE booking_id=b.id) movements,
  (SELECT count(*)::int FROM public.shift_payments WHERE booking_id=b.id) shift_entries
  FROM public.bookings b WHERE b.id=$1`,[booking])).rows[0];
 const before=await financial();assert.equal(before.movements,0);assert.equal(before.shift_entries,0);
 stage='owner upload/upsert';
 for(let i=0;i<2;i++){const r=await request('/storage/v1/object/payment-proofs/'+path,tokens.customer,png,{raw:true,headers:{'x-upsert':'true'}});assert.equal(r.status,200,await r.text());}checks.push('customer real upload and upsert');
 const attached=await rpc('customer','attach_my_booking_receipt',{p_booking_id:booking,p_receipt_url:path});assert.equal(attached.receipt_url,path);checks.push('Mobile-shaped private path attaches through canonical RPC');
 const download=async actor=>request('/storage/v1/object/authenticated/payment-proofs/'+path,tokens[actor],undefined,{method:'GET'});
 for(const actor of ['customer','owner','cashier']){const r=await download(actor);assert.equal(r.status,200);assert.deepEqual(Buffer.from(await r.arrayBuffer()),png);}checks.push('customer/branch owner/authorized cashier download exact bytes');
 stage='denials';
 await denied(download('outsider'));await denied(request('/storage/v1/object/public/payment-proofs/'+path,null,undefined,{method:'GET'}));checks.push('unrelated customer and anonymous public download denied');
 await denied(request('/storage/v1/object/payment-proofs/'+path,tokens.cashier,png,{raw:true,headers:{'x-upsert':'true'}}));
 await denied(request('/storage/v1/object/payment-proofs/'+state.outsider.id+'/'+booking+'/receipt.png',tokens.outsider,png,{raw:true}));checks.push('cashier and mismatched customer/booking uploads denied');
 await denied(request('/storage/v1/object/payment-proofs/'+fixture.customer+'/'+journey.booking.primary_booking_id+'/receipt.png',tokens.customer,png,{raw:true}));checks.push('completed-session proof writes denied');
 await denied(request('/storage/v1/object/payment-proofs/'+fixture.customer+'/'+booking+'/receipt.pdf',tokens.customer,Buffer.from('{}'),{raw:true,headers:{'Content-Type':'application/json'}}));checks.push('non-allowed content type rejected');
 const grant=enabled=>rpc('owner','set_staff_permission',{p_lounge_id:fixture.lounge,p_target_user_id:fixture.cashier,p_permission_key:'billing_checkout',p_is_enabled:enabled});
 try{await grant(false);await denied(download('cashier'));await denied(request('/storage/v1/object/sign/payment-proofs/'+path,tokens.cashier,{expiresIn:60}));checks.push('revoked cashier existing JWT cannot download or mint signed URL');}finally{await grant(true);}
 stage='private signed download';
 const signed=await json('/storage/v1/object/sign/payment-proofs/'+path,tokens.cashier,{expiresIn:60});const signedUrl=new URL('/storage/v1'+signed.signedURL,base);assert.equal(signedUrl.origin,base);const read=await fetch(signedUrl,{redirect:'error'});assert.equal(read.status,200);assert.deepEqual(Buffer.from(await read.arrayBuffer()),png);checks.push('Dashboard-shaped signed URL reads private proof; URL/token not recorded');
 const deletion=await request('/storage/v1/object/payment-proofs',tokens.customer,{prefixes:[path]},{method:'DELETE'});assert.ok(deletion.status<500);await deletion.arrayBuffer();const retained=await download('customer');assert.equal(retained.status,200);assert.deepEqual(Buffer.from(await retained.arrayBuffer()),png);checks.push('client deletion has no effect on retained proof');
 const after=await financial();assert.deepEqual(after,before);checks.push('proof attachment changes no payment/movement/shift ledger state');
 await writeFile(report,JSON.stringify({environment:base,booking,checks,financial:{payment_status:after.payment_status,movements:after.movements,shift_entries:after.shift_entries,unchangedByProof:true},evidence:'Real GoTrue/PostgREST/Storage requests plus independent local SQL reads; no rendered UI or external payment acceptance',limitation:'New payment-proofs path only; legacy buckets not imported; signed URL is a time-limited bearer capability'},null,2));console.log(checks.length+' focused real local receipt Storage/authorization/accounting groups passed.');
}catch(error){console.error('Storage acceptance failed at '+stage+': '+error.message);process.exitCode=1;}finally{await c.end();}
