// Add missing PUBLIC reference data only to the explicitly marked synthetic stack.
// No schema changes, production export, destructive reset or existing-row updates.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
const [directory,report,mode]=process.argv.slice(2);
assert.equal(mode,'--apply-local','Explicit synthetic-local preparation required');
const load=async n=>JSON.parse(await readFile(resolve(directory,n),'utf8'));
const s=await load('status.json'),f=await load('business-fixture.json');
const u=new URL(s.DB_URL);assert.equal(s.API_URL,'http://127.0.0.1:56821');assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,'56822');
const {Client}=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'))('pg');
const c=new Client({connectionString:s.DB_URL});await c.connect();
try{
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');
 await c.query('BEGIN');await c.query("SET LOCAL lock_timeout='5s'; SELECT pg_advisory_xact_lock(hashtextextended('playspot-local-room-space-catalog',0))");
 const inserted=[];
 for(const [index,[name,label]]of [['open_area','Open Area'],['standard_room','Standard Room'],['vip_room','VIP Room']].entries()){
  inserted.push(...(await c.query(`INSERT INTO public.space_types(name,label,sort_order)
   SELECT $1,$2,$3 WHERE NOT EXISTS(SELECT 1 FROM public.space_types WHERE name=$1) RETURNING id,name`,[name,label,index])).rows);
 }
 await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[f.owner,JSON.stringify({sub:f.owner,role:'authenticated'})]);
 await c.query('SET LOCAL ROLE authenticated');const visible=(await c.query('SELECT id,name,label FROM public.space_types ORDER BY sort_order,name')).rows;
 for(const key of ['open_area','standard_room','vip_room'])assert.ok(visible.some(x=>x.name===key));
 await c.query('RESET ROLE');await c.query('COMMIT');
 await writeFile(report,JSON.stringify({environment:s.API_URL,purpose:'Synthetic reference catalogue required by actual room editor',inserted,ownerVisible:visible,existingRowsOverwritten:false,schemaChanged:false,productionCompatibility:'NOT VERIFIED',releaseGate:'HOLD'},null,2)+'\n');
 console.log(JSON.stringify({inserted:inserted.length,visible:visible.length,report}));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error('Local reference catalogue failed:',e.code??'',e.message);process.exitCode=1;}finally{await c.end();}
