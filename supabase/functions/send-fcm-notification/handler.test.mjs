import {readFile} from 'node:fs/promises';
import {stripTypeScriptTypes} from 'node:module';
import vm from 'node:vm';
import test from 'node:test';
import assert from 'node:assert/strict';

const source=stripTypeScriptTypes((await readFile(new URL('./index.ts',import.meta.url),'utf8'))
  .replace(/^import .*;\r?\n/gm,''));

function fixture(overrides={}) {
  const calls={constructors:0,tokens:0,sends:[],updates:[],deletes:[]};
  let handler;
  const credential={getAccessToken:async()=>{calls.tokens++;return overrides.token?.()??{token:'fixture-token'};}};
  class GoogleAuth {
    constructor(){calls.constructors++;}
    async getClient(){return credential;}
  }
  const supabase={
    rpc:async()=>({data:'fixture-server-secret',error:null}),
    from:table=>({
      select:()=>{
        const resultForTable=()=>{
          if(table==='profiles') {
            return {data:{fcm_token:'device-token',language:'ar',...overrides.profile},error:null};
          }
          if(table==='notification_settings') {
            return {data:overrides.settings??{},error:null};
          }
          if(table==='user_devices') {
            return {data:overrides.devices??[],error:null};
          }
          return {data:null,error:null};
        };
        return {
          eq:()=>{
            const res=resultForTable();
            return {
              maybeSingle:async()=>res,
              then:(resolve,reject)=>Promise.resolve(res).then(resolve,reject),
            };
          },
        };
      },
      update:values=>({
        eq:async(col,val)=>{
          calls.updates.push({table,values,col,val});
          return {error:null};
        },
      }),
      delete:()=>({
        eq:(col1,val1)=>({
          eq:async(col2,val2)=>{
            calls.deletes.push({table,filters:{[col1]:val1,[col2]:val2}});
            return {error:null};
          },
        }),
      }),
    }),
  };
  vm.runInNewContext(source,{
    GoogleAuth,createClient:()=>supabase,
    Deno:{env:{get:key=>key==='FIREBASE_PRIVATE_KEY'?'fixture-private-key':'fixture'},serve:value=>{handler=value;}},
    fetch:async(url,options)=>{
      calls.sends.push({url,options});
      if(overrides.fetchResponse) return overrides.fetchResponse(url,options);
      return Response.json({name:'sent'});
    },
    Request,Response,TextEncoder,console:{error:()=>{},log:()=>{}},
  });
  const defaultRecord={
    id:'notice',
    user_id:'user',
    type:'booking_confirmed',
    title_ar:'حجز',
    title_en:'Booking',
    body_ar:'تم التأكيد',
    body_en:'Confirmed',
  };
  const request=(key='fixture-server-secret',recordOverrides={})=>new Request('https://fixture.invalid',{
    method:'POST',
    headers:{apikey:key},
    body:JSON.stringify({record:{...defaultRecord,...overrides.record,...recordOverrides}}),
  });
  return {calls,send:(key,recordOverrides)=>handler(request(key,recordOverrides))};
}

test('sequential requests reuse one credential client and ask it for a current token each time',async()=>{
  let token='first';const f=fixture({token:()=>({token})});
  assert.equal((await f.send()).status,200);token='after-library-refresh';
  assert.equal((await f.send()).status,200);
  assert.equal(f.calls.constructors,1);assert.equal(f.calls.tokens,2);
  assert.equal(f.calls.sends[0].options.headers.Authorization,'Bearer first');
  assert.equal(f.calls.sends[1].options.headers.Authorization,'Bearer after-library-refresh');
});

test('concurrent notification requests retain the shared GoogleAuth instance',async()=>{
  const f=fixture();const responses=await Promise.all(Array.from({length:12},()=>f.send()));
  assert.ok(responses.every(r=>r.status===200));assert.equal(f.calls.constructors,1);
  assert.equal(f.calls.sends.length,12);
});

test('an OAuth failure does not poison the shared client for later requests',async()=>{
  let unavailable=true;const f=fixture({token:()=>{if(unavailable)throw Error('fixture outage');return {token:'recovered'};}});
  assert.equal((await f.send()).status,500);assert.equal(f.calls.sends.length,0);
  unavailable=false;assert.equal((await f.send()).status,200);assert.equal(f.calls.constructors,1);
});

test('unauthorized callers never request OAuth tokens or send a push',async()=>{
  const f=fixture();assert.equal((await f.send('public-anon-key')).status,401);
  assert.equal(f.calls.tokens,0);assert.equal(f.calls.sends.length,0);
});

for(const options of [
  {settings:{push_enabled:false}},
  {settings:{booking_updates:false}},
  {profile:{notification_preferences:{push_notifications_enabled:false}}},
  {profile:{fcm_token:null},devices:[]},
]) {
  test(`recipient opt-out or missing device is respected: ${JSON.stringify(options)}`,async()=>{
    const f=fixture(options);assert.equal((await f.send()).status,200);
    assert.equal(f.calls.tokens,0);assert.equal(f.calls.sends.length,0);
    const audit=f.calls.updates.find(u=>u.table==='notifications');
    assert.equal(audit?.values.push_status,'skipped');
  });
}

test('N-04: profile.language = en produces English title and body even when record omits language',async()=>{
  const f=fixture({profile:{language:'en'}});
  const res=await f.send();
  assert.equal(res.status,200);
  const message=JSON.parse(f.calls.sends[0].options.body).message;
  assert.equal(message.token,'device-token');
  assert.equal(message.notification.title,'Booking');
  assert.equal(message.notification.body,'Confirmed');
  assert.equal(message.data.notification_id,'notice');
  assert.equal('topic' in message,false);
});

test('N-04: profile.language = ar produces Arabic title and body',async()=>{
  const f=fixture({profile:{language:'ar'}});
  const res=await f.send();
  assert.equal(res.status,200);
  const message=JSON.parse(f.calls.sends[0].options.body).message;
  assert.equal(message.notification.title,'حجز');
  assert.equal(message.notification.body,'تم التأكيد');
});

test('N-08: user with two user_devices tokens receives one send per device and prunes only UNREGISTERED',async()=>{
  const f=fixture({
    profile:{fcm_token:null,language:'en'},
    devices:[{token:'token-device-a'},{token:'token-device-b'}],
    fetchResponse:async(_url,options)=>{
      const body=JSON.parse(options.body);
      if(body.message.token==='token-device-b') {
        return new Response(JSON.stringify({error:{status:'NOT_FOUND',message:'UNREGISTERED'}}),{status:404});
      }
      return Response.json({name:'sent'});
    },
  });
  const res=await f.send();
  assert.equal(res.status,200);
  assert.equal(f.calls.sends.length,2);
  assert.deepEqual(
    f.calls.sends.map(s=>JSON.parse(s.options.body).message.token).sort(),
    ['token-device-a','token-device-b'],
  );
  assert.equal(f.calls.deletes.length,1);
  assert.deepEqual(f.calls.deletes[0],{
    table:'user_devices',
    filters:{user_id:'user',token:'token-device-b'},
  });
  const audit=f.calls.updates.find(u=>u.table==='notifications');
  assert.equal(audit?.values.push_status,'partial');
  assert.ok(audit?.values.push_attempted_at);
});

test('N-09: FCM error records push_status=failed and push_error on notifications row',async()=>{
  const f=fixture({
    fetchResponse:async()=>new Response(JSON.stringify({error:{status:'INTERNAL',message:'FCM down'}}),{status:500}),
  });
  const res=await f.send();
  assert.equal(res.status,502);
  const audit=f.calls.updates.find(u=>u.table==='notifications');
  assert.equal(audit?.values.push_status,'failed');
  assert.ok(audit?.values.push_attempted_at);
  assert.match(audit?.values.push_error ?? '',/FCM down/);
});

test('N-17: booking_updates=false does not silence staff_alert; staff_alerts=false does',async()=>{
  const fAllowed=fixture({
    settings:{push_enabled:true,booking_updates:false,staff_alerts:true},
    record:{type:'staff_alert'},
  });
  assert.equal((await fAllowed.send()).status,200);
  assert.equal(fAllowed.calls.sends.length,1);

  const fBlocked=fixture({
    settings:{push_enabled:true,booking_updates:true,staff_alerts:false},
    record:{type:'staff_alert'},
  });
  assert.equal((await fBlocked.send()).status,200);
  assert.equal(fBlocked.calls.sends.length,0);
});
