// New synthetic branch for actual Dart data-source acceptance. Existing fixtures unchanged.
import assert from 'node:assert/strict';import {readFile,writeFile} from 'node:fs/promises';import {resolve} from 'node:path';import {createRequire} from 'node:module';import {randomUUID,randomBytes} from 'node:crypto';import {grantOperationalFixturePermissions} from './cashier-permissions.mjs';
const [directory]=process.argv.slice(2);const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));const status=await load('status.json'),original=await load('business-fixture.json'),accounts=await load('accounts.json');const u=new URL(status.DB_URL);assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
let fixture;try{fixture=await load('activity-client-input.json');}catch(e){if(e.code!=='ENOENT')throw e;}
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json')),{Client}=require('pg'),c=new Client({connectionString:status.DB_URL});await c.connect();
try{assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 if(!fixture){fixture={lounge:randomUUID(),room:randomUUID(),cards:randomUUID(),game:randomUUID(),owner:original.owner,cashier:original.cashier,customer:original.customer};await c.query('BEGIN');
 await c.query("INSERT INTO public.lounges(id,owner_id,name,name_ar,name_en,status,is_active,is_open,allow_cash_payment,require_prepaid_first_time,allow_future_bookings,allow_request_without_shift,require_deposit_for_future,future_deposit_percentage,opening_time,closing_time,timezone,instapay_account) VALUES($1,$2,'SYNTHETIC ACTIVITY CLIENT ACCEPTANCE','اختبار عميل الأنشطة','Synthetic activity clients','active',true,true,true,false,true,true,true,20,'00:00','23:59','Africa/Cairo','synthetic@invalid')",[fixture.lounge,fixture.owner]);
 await c.query("INSERT INTO public.lounge_staff(lounge_id,user_id,role) VALUES($1,$2,'lounge_owner'),($1,$3,'cashier')",[fixture.lounge,fixture.owner,fixture.cashier]);
 await c.query("INSERT INTO public.lounge_role_permissions(lounge_id,role,permission_key,is_enabled) SELECT $1,role,permission_key,is_enabled FROM public.lounge_role_permissions WHERE lounge_id=$2 AND role='owner'",[fixture.lounge,original.lounge]);
 await c.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1,'synthetic-client-cards','كوتشينة / Cards','tabletop'),($2,'synthetic-client-football-game','لعبة كورة / Football','game')",[fixture.cards,fixture.game]);
 await c.query('COMMIT');await writeFile(resolve(directory,'activity-client-input.json'),JSON.stringify(fixture,null,2),{mode:0o600});
 }
 const tokens={};async function request(path,token,body){const r=await fetch(status.API_URL+path,{method:'POST',redirect:'error',headers:{apikey:status.ANON_KEY,Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(body),signal:AbortSignal.timeout(20000)});const b=await r.json();if(!r.ok)throw Error('Local fixture authorization rejected at '+path+': '+b.code+' '+b.message);return b;}
 // Staff overrides in this baseline have a global user/key uniqueness rule.
 // A distinct synthetic branch cashier avoids altering that unrelated contract.
 let branchCashier;try{branchCashier=await load('activity-client-account.json');}catch(e){if(e.code!=='ENOENT')throw e;}
 if(!branchCashier){const email='playspot.activity.cashier.'+randomUUID()+'@example.invalid',password=randomBytes(24).toString('base64url');
  const created=await request('/auth/v1/admin/users',status.SERVICE_ROLE_KEY,{email,password,email_confirm:true,user_metadata:{full_name:'SYNTHETIC ACTIVITY CASHIER'}});
  branchCashier={id:created.id,email,password,persona:'cashier'};assert.ok(branchCashier.id);await writeFile(resolve(directory,'activity-client-account.json'),JSON.stringify(branchCashier,null,2),{mode:0o600});
 }
 await c.query("UPDATE public.profiles SET role='cashier',lounge_id=$1,is_setup_completed=true WHERE id=$2",[fixture.lounge,branchCashier.id]);
 await c.query("INSERT INTO public.lounge_staff(lounge_id,user_id,role) VALUES($1,$2,'cashier') ON CONFLICT DO NOTHING",[fixture.lounge,branchCashier.id]);
 fixture.cashier=branchCashier.id;await writeFile(resolve(directory,'activity-client-input.json'),JSON.stringify(fixture,null,2),{mode:0o600});
 const selectedAccounts=[...accounts.filter(a=>a.persona!=='cashier'),branchCashier];
 for(const a of selectedAccounts)tokens[a.persona]=(await request('/auth/v1/token?grant_type=password',status.ANON_KEY,{email:a.email,password:a.password})).access_token;
 await grantOperationalFixturePermissions((who,name,body)=>request('/rest/v1/rpc/'+name,tokens[who],body),fixture);
 const shift=await request('/rest/v1/rpc/open_lounge_shift',tokens.cashier,{p_lounge_id:fixture.lounge,p_starting_cash:0,p_notes:'SYNTHETIC ACTIVITY CLIENT ACCEPTANCE'});fixture.shift=shift.id;assert.ok(fixture.shift);await writeFile(resolve(directory,'activity-client-input.json'),JSON.stringify(fixture,null,2),{mode:0o600});
 console.log('Separate synthetic activity-client branch and real scoped permissions ready; existing fixtures/accounts preserved.');
}catch(e){await c.query('ROLLBACK');console.error(e.code??'',e.message);process.exitCode=1;}finally{await c.end();}
