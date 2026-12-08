// Dedicated synthetic branch; preserves earlier fixtures and Auth accounts.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {createRequire} from 'node:module';
import {randomUUID} from 'node:crypto';
import {grantOperationalFixturePermissions} from './cashier-permissions.mjs';
const [directory]=process.argv.slice(2),load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const s=await load('status.json'),f=await load('business-fixture.json'),accounts=await load('accounts.json');
assert.equal(s.API_URL,'http://127.0.0.1:56821');const u=new URL(s.DB_URL);assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME,'package.json')),{Client}=require('pg'),c=new Client({connectionString:s.DB_URL});await c.connect();
try{
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');
 let fixture;try{fixture=await load('no-deposit-client-input.json');}catch(e){if(e.code!=='ENOENT')throw e;}
 if(!fixture){fixture={lounge:randomUUID(),room:randomUUID(),cards:randomUUID(),owner:f.owner,cashier:f.cashier,customer:f.customer};
  await c.query('BEGIN');
  await c.query("INSERT INTO public.lounges(id,owner_id,name,status,is_active,is_open,allow_cash_payment,allow_future_bookings,allow_request_without_shift,require_deposit_for_future,require_prepaid_first_time,instapay_account) VALUES($1,$2,'SYNTHETIC NO DEPOSIT CLIENTS','active',true,true,false,true,true,false,false,'synthetic-postpay@invalid')",[fixture.lounge,f.owner]);
  await c.query("INSERT INTO public.lounge_staff(lounge_id,user_id,role) VALUES($1,$2,'lounge_owner'),($1,$3,'cashier')",[fixture.lounge,f.owner,f.cashier]);
  await c.query('INSERT INTO public.lounge_role_permissions(lounge_id,role,permission_key,is_enabled) SELECT $1,role,permission_key,is_enabled FROM public.lounge_role_permissions WHERE lounge_id=$2',[fixture.lounge,f.lounge]);
  await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1::uuid,'synthetic-postpay-'||$1::text,'كوتشينة / Cards','tabletop')",[fixture.cards]);
  await c.query('COMMIT');await writeFile(resolve(directory,'no-deposit-client-input.json'),JSON.stringify(fixture,null,2));
 }
 const tokens={};async function request(path,token,body){const r=await fetch(s.API_URL+path,{method:'POST',redirect:'error',headers:{apikey:s.ANON_KEY,Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(body)});const b=await r.json();if(!r.ok)throw Error(path+': '+b.code);return b;}
 for(const a of accounts)tokens[a.persona]=(await request('/auth/v1/token?grant_type=password',s.ANON_KEY,{email:a.email,password:a.password})).access_token;
 await grantOperationalFixturePermissions((who,name,body)=>request('/rest/v1/rpc/'+name,tokens[who],body),fixture);
 const shift=await request('/rest/v1/rpc/open_lounge_shift',tokens.cashier,{p_lounge_id:fixture.lounge,p_starting_cash:0,p_notes:'SYNTHETIC POSTPAY ONLY'});fixture.shift=shift.id;assert.ok(fixture.shift);
 await writeFile(resolve(directory,'no-deposit-client-input.json'),JSON.stringify(fixture,null,2));
 console.log('Dedicated synthetic no-deposit branch ready; previous data/accounts preserved.');
}catch(e){await c.query('ROLLBACK');console.error(e.code??'',e.message);process.exitCode=1;}finally{await c.end();}
