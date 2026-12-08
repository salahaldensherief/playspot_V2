// Independent read-only ledger verification of the actual Dashboard repository run.
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import assert from 'node:assert/strict';
const require=createRequire(new URL('../../supabase/tests/runtime/package.json',import.meta.url));
const {Client}=require('pg');
const [directory,clientReport,output]=process.argv.slice(2);
const status=JSON.parse(await readFile(resolve(directory,'status.json'),'utf8'));
const result=JSON.parse(await readFile(clientReport,'utf8'));
assert.equal(status.API_URL,'http://127.0.0.1:56821');
assert.equal(result.environment,status.API_URL);
const url=new URL(status.DB_URL);assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const client=new Client({connectionString:status.DB_URL});await client.connect();
try{
 await client.query('BEGIN READ ONLY');
 assert.equal((await client.query("SELECT count(*)::int n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,1);
 const r=(await client.query(`SELECT
  (SELECT sum(amount_minor) FROM private.booking_money_movements WHERE booking_id=$1) net_minor,
  (SELECT sum(commission_minor) FROM private.booking_money_movements WHERE booking_id=$1) commission_minor,
  (SELECT count(*) FROM private.booking_money_movements WHERE booking_id=$1 AND movement_type='refund') reversal_count,
  (SELECT amount*100 FROM public.payments WHERE booking_id=$1) payment_minor,
  (SELECT sum(amount)*100 FROM public.shift_payments WHERE booking_id=$1 AND shift_id=$2) drawer_in_minor,
  (SELECT sum(e.amount)*100 FROM public.shift_expenses e JOIN private.booking_refund_requests r ON r.shift_expense_id=e.id WHERE r.booking_id=$1 AND e.shift_id=$2) drawer_out_minor,
  (SELECT count(*) FROM private.booking_refund_requests WHERE booking_id=$1 AND status='completed') completed_requests,
  (SELECT count(*) FROM public.audit_events WHERE booking_id=$1 AND event_code='payment_refunded' AND payload->>'stage'='initiated') initiated_audits,
  (SELECT count(*) FROM public.audit_events WHERE booking_id=$1 AND event_code='payment_refunded' AND payload->>'stage'='completed') completed_audits,
  (SELECT count(*) FROM public.payments WHERE booking_id=$1) payment_rows`,[result.booking,result.shift])).rows[0];
 const actual=Object.fromEntries(Object.entries(r).map(([k,v])=>[k,Number(v)]));
 assert.deepEqual(actual,{net_minor:0,commission_minor:0,reversal_count:2,payment_minor:0,
   drawer_in_minor:result.grossMinor,drawer_out_minor:result.grossMinor,
   completed_requests:2,initiated_audits:2,completed_audits:2,payment_rows:1});
 await client.query('COMMIT');
 await writeFile(output,JSON.stringify({environment:result.environment,booking:result.booking,actual,
  evidence:'Independent read-only local SQL after actual Dashboard repository Auth/RPC test',
  externalMoney:false,hostedCompatibility:false,renderedBrowserAcceptance:false},null,2));
 console.log('Independent Dashboard refund ledger, commission, drawer, audit and payment reconciliation passed.');
}finally{await client.end();}
