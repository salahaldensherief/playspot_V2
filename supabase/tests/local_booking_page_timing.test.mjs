// Isolated synthetic environment only. Never initialize or reset a hosted project.
import {readFile,writeFile} from 'node:fs/promises';
import assert from 'node:assert/strict';

const p=process.env.PLAYSPOT_PRIVATE_DIR+'/';

assert.ok(process.env.PLAYSPOT_PRIVATE_DIR, 'Provide the protected isolated private directory');
const s=JSON.parse(await readFile(p+'status.json','utf8')),f=JSON.parse(await readFile(p+'lab-fixture.json','utf8')),accounts=JSON.parse(await readFile(p+'lab-accounts.json','utf8'));
assert.equal(s.API_URL,'http://127.0.0.1:56821');

async function api(path,token,body){const r=await fetch(s.API_URL+path,{method:'POST',redirect:'error',signal:AbortSignal.timeout(10000),headers:{apikey:s.ANON_KEY,Authorization:'Bearer '+(token??s.ANON_KEY),'Content-Type':'application/json'},body:JSON.stringify(body)});
return {status:r.status,data:await r.json()};
}
const tokens={};
for(const role of ['owner','cashier','staff']){const a=accounts.find(x=>x.persona===role);
const r=await api('/auth/v1/token?grant_type=password',null,{email:a.email,password:a.password});
assert.equal(r.status,200);
tokens[role]=r.data.access_token;
}
const rpc='/rest/v1/rpc/get_lounge_bookings_page';
const result=await api(rpc,tokens.owner,{p_lounge_id:f.ids.branchA,p_page:1,p_page_size:100});
assert.equal(result.status,200);
const data=result.data.map(x=>x.data);
const open=data.find(x=>x.id===f.ids.booking2ActiveOpenTime),fixed=data.find(x=>x.id===f.ids.booking1ActiveFixed);
assert.equal(open.is_open_time,true);
assert.equal(fixed.is_open_time,false);
assert.ok(open.open_time_started_at);
assert.ok(open.open_time_pricing_snapshot.hourly_rate);
assert.equal(open.open_time_closed_at,null);
assert.ok(Date.parse(fixed.scheduled_end_utc)>Date.parse(fixed.scheduled_start_utc));
assert.ok(Math.abs(Date.now()-Date.parse(open.server_now_utc))<15000);
for(const role of ['cashier','staff']){const r=await api(rpc,tokens[role],{p_lounge_id:f.ids.branchB});
assert.ok(r.status>=400,'Foreign-branch read denied');
}const anonymous=await api(rpc,null,{p_lounge_id:f.ids.branchA});
assert.ok(anonymous.status>=400);

for (const name of ['get_all_bookings_admin','get_live_bookings_with_items']) {
  const res=await api('/rest/v1/rpc/'+name,tokens.owner,{p_lounge_id:f.ids.branchA});
  assert.equal(res.status,200,name);
  const rows=Array.isArray(res.data)?res.data:res.data.data;
  const item=rows.map(row=>row.data??row).find(row=>row.id===f.ids.booking2ActiveOpenTime);
  assert.equal(item.is_open_time,true,name+' Open Time classification');
  assert.ok(item.open_time_started_at,name+' canonical start');
  assert.ok(item.server_now_utc,name+' server clock');
  for(const persona of ['cashier','staff']) {
    const denied=await api('/rest/v1/rpc/'+name,tokens[persona],{p_lounge_id:f.ids.branchB});
    assert.ok(denied.status>=400,name+' foreign branch denied');
  }
}
const evidence={allThreeReadRoutesVerified:true,authorizedOwner:true,openTimeFields:true,immutableSnapshotRate:open.open_time_pricing_snapshot.hourly_rate,authoritativeUtcSchedule:true,serverClock:true,cashierForeignBranchDenied:true,staffForeignBranchDenied:true,anonymousDenied:true,fixedTotal:fixed.total_price,openTotal:open.total_price};
await writeFile(process.env.PLAYSPOT_EVIDENCE_DIR+'/backend-tests.json',JSON.stringify(evidence,null,2));
console.log(JSON.stringify(evidence));

