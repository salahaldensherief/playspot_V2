// Actual local Deno handler authorization, not the Node handler fixtures.
import {readFile,writeFile} from 'node:fs/promises';import {resolve} from 'node:path';import {randomBytes} from 'node:crypto';import assert from 'node:assert/strict';
const [directory,report]=process.argv.slice(2),load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const status=await load('status.json'),accounts=await load('accounts.json'),fixture=await load('business-fixture.json');const base='http://127.0.0.1:56821';assert.equal(status.API_URL,base);const tokens={},checks=[];let state;try{state=await load('edge-state.json');}catch(e){if(e.code!=='ENOENT')throw e;state={email:'playspot.edge.staff.20261031@example.invalid',password:randomBytes(24).toString('base64url')};await writeFile(resolve(directory,'edge-state.json'),JSON.stringify(state),{mode:0o600});}
async function request(path,token,body,method='POST'){return fetch(base+path,{method,redirect:'error',headers:{apikey:status.ANON_KEY,...(token?{Authorization:'Bearer '+token}:{}),'Content-Type':'application/json'},body:body===undefined?undefined:JSON.stringify(body),signal:AbortSignal.timeout(30000)});}
for(const a of accounts){const r=await request('/auth/v1/token?grant_type=password',status.ANON_KEY,{email:a.email,password:a.password});assert.equal(r.status,200);tokens[a.persona]=(await r.json()).access_token;}
const body={email:state.email,password:state.password,full_name:'LOCAL SYNTHETIC EDGE STAFF',lounge_id:fixture.lounge,role:'cashier'};
try{
 for(const [label,path,token,payload,expected]of[
  ['missing JWT request denied','create-lounge-staff',null,body,401],
  ['customer cannot create staff','create-lounge-staff',tokens.customer,body,403],
  ['owner cannot create privileged role','create-lounge-staff',tokens.owner,{...body,role:'owner'},400],
  ['venue owner cannot provision platform owner','create-lounge-owner',tokens.owner,{email:state.email,password:state.password,name:'LOCAL SYNTHETIC DENIED OWNER'},403],
 ]){const r=await request('/functions/v1/'+path,token,payload);const response=await r.json();assert.equal(r.status,expected,label+' HTTP '+r.status+' '+String(response.error??response.message??''));checks.push(label);}
 if(!state.created){const r=await request('/functions/v1/create-lounge-staff',tokens.owner,body);const result=await r.json();assert.equal(r.status,201,'Owner staff creation failed: '+String(result.error??''));state.created=result;await writeFile(resolve(directory,'edge-state.json'),JSON.stringify(state),{mode:0o600});}
 checks.push('authorized owner invokes actual staff handler');
 const login=await request('/auth/v1/token?grant_type=password',status.ANON_KEY,{email:state.email,password:state.password});assert.equal(login.status,200);const auth=await login.json();
 const profile=await request('/rest/v1/profiles?id=eq.'+auth.user.id+'&select=id,role,lounge_id',auth.access_token,undefined,'GET');assert.equal(profile.status,200);const rows=await profile.json();assert.equal(rows[0].role,'cashier');assert.equal(rows[0].lounge_id,fixture.lounge);checks.push('created staff authenticates through real GoTrue and reads correct branch/profile');
 const duplicate=await request('/functions/v1/create-lounge-staff',tokens.owner,body);assert.equal(duplicate.status,201);assert.equal((await duplicate.json()).user_id,auth.user.id);checks.push('duplicate email does not create another staff account');
 await writeFile(report,JSON.stringify({environment:base,checks,staff:auth.user.id,evidence:'Real local Edge Runtime, canonical index.ts, GoTrue/PostgREST and actual owner/customer JWTs',limitation:'No external FCM/geocoding, destructive handlers, hosted compatibility or rendered UI acceptance'},null,2));console.log(checks.length+' actual local Edge/Auth/authorization groups passed.');
}catch(error){console.error('Actual local Edge acceptance failed: '+error.message);process.exitCode=1;}
