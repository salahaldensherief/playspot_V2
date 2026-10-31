// Keep synthetic fixture grants consistent with Dashboard's fail-closed alias AND.
import {readFile,writeFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';
const catalogue=JSON.parse(await readFile(new URL('synthetic-permissions.json',import.meta.url),'utf8'));
function effective(rows){
 const grants={};for(const row of rows){const key=catalogue.aliases[row.permission_key]??row.permission_key;grants[key]=(grants[key]??true)&&row.is_enabled;}
 return Object.fromEntries(catalogue.cashierCapabilities.map(key=>[key,grants[key]===true]));
}
export async function grantOperationalFixturePermissions(rpc,fixture){
 const before=effective(await rpc('cashier','get_my_permissions',{p_lounge_id:fixture.lounge}));
 const keys=catalogue.keys.filter(key=>catalogue.cashierCapabilities.includes(catalogue.aliases[key]??key));
 for(const permission of keys){
  const receipt=await rpc('owner','set_staff_permission',{p_lounge_id:fixture.lounge,p_target_user_id:fixture.cashier,p_permission_key:permission,p_is_enabled:true});
  assert.equal(receipt.success,true);assert.equal(receipt.permission_key,permission);
 }
 const after=effective(await rpc('cashier','get_my_permissions',{p_lounge_id:fixture.lounge}));
 for(const granted of Object.values(after))assert.equal(granted,true,'Client alias normalization must preserve intended fixture capability');
 return {before,after,keys,evidence:'Real owner grants and cashier get_my_permissions; same deny-wins alias normalization as Dashboard; not rendered UI acceptance'};
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
 const [directory,report]=process.argv.slice(2);
 const load=async name=>JSON.parse(await readFile(resolve(directory,name),'utf8'));
 const status=await load('status.json'),fixture=await load('business-fixture.json'),accounts=await load('accounts.json');
 const base='http://127.0.0.1:56821';assert.equal(status.API_URL,base);const tokens={};
 async function request(path,token,body){const r=await fetch(base+path,{method:'POST',redirect:'error',headers:{apikey:status.ANON_KEY,Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(body),signal:AbortSignal.timeout(15000)});const result=await r.json();if(!r.ok)throw new Error('Local permission API rejected request: '+result.code);return result;}
 for(const a of accounts)tokens[a.persona]=(await request('/auth/v1/token?grant_type=password',status.ANON_KEY,{email:a.email,password:a.password})).access_token;
 const result=await grantOperationalFixturePermissions((actor,name,body)=>request('/rest/v1/rpc/'+name,tokens[actor],body),fixture);
 await writeFile(report,JSON.stringify({environment:base,...result},null,2));console.log('Real cashier permission catalogue and client alias alignment passed.');
}
