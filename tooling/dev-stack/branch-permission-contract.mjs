// Isolated PostgreSQL authorization evidence, never hosted or interactive UI.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID,createHash} from 'node:crypto';
const [directory,report,mode]=process.argv.slice(2);
const load=async name=>JSON.parse(await readFile(resolve(directory,name),'utf8'));
const status=await load('status.json'),f=await load('business-fixture.json');
const url=new URL(status.DB_URL);assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json')),{Client}=require('pg');
const c=new Client({connectionString:status.DB_URL});await c.connect();
const migration='20261102153150_branch_scoped_staff_permission_uniqueness.sql';
const sql=await readFile(new URL('../../supabase/migrations/'+migration,import.meta.url),'utf8');
const patch=sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,'');
const tests=[],branch=randomUUID(),foreign=randomUUID();
async function actor(id){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[id??'',JSON.stringify({...(id?{sub:id}:{}),role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');}
const rpc=async(name,args)=>(await c.query(`SELECT to_jsonb(public.${name}(${args.map((_,i)=>'$'+(i+1)).join(',')})) r`,args)).rows[0].r;
async function denied(name,fn,code='42501'){await c.query('SAVEPOINT denied');let error;try{await fn()}catch(e){error=e}await c.query('ROLLBACK TO SAVEPOINT denied');assert.equal(error?.code,code,name);tests.push(name);}
try{
 assert.equal((await c.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n,'1');
 await c.query('BEGIN');const before=(await c.query('SELECT to_jsonb(s) row FROM public.staff_permissions s ORDER BY id')).rows;
 if(mode!=='--installed-local')await c.query(patch);
 assert.deepEqual((await c.query('SELECT to_jsonb(s) row FROM public.staff_permissions s ORDER BY id')).rows,before);tests.push('constraint replacement preserves every existing permission row');
 await c.query("INSERT INTO public.lounges(id,name,owner_id) VALUES($1,'SYNTHETIC SECOND BRANCH',$3),($2,'SYNTHETIC FOREIGN BRANCH',$4)",[branch,foreign,f.owner,f.customer]);
 await c.query("INSERT INTO public.lounge_staff(lounge_id,user_id,role) VALUES($1,$2,'cashier')",[branch,f.cashier]);
 await actor(f.owner);await rpc('set_staff_permission',[f.lounge,f.cashier,'sessions_control',true]);await rpc('set_staff_permission',[branch,f.cashier,'sessions_control',false]);tests.push('owner writes independent same-key overrides in two branches');
 await actor(f.cashier);assert.equal(await rpc('has_lounge_permission',[f.lounge,'sessions_control']),true);assert.equal(await rpc('has_lounge_permission',[branch,'sessions_control']),false);tests.push('same cashier granted branch A denied branch B');
 const permissions=await rpc('get_my_permissions',[branch]);assert.equal(permissions.find(p=>p.permission_key==='sessions_control').is_enabled,false);tests.push('Dashboard explicit branch permission read returns branch override');
 await denied('cashier cannot self-grant second branch',()=>rpc('set_staff_permission',[branch,f.cashier,'sessions_control',true]));
 await actor(f.owner);await denied('owner cannot administer foreign branch',()=>rpc('set_staff_permission',[foreign,f.cashier,'sessions_control',true]));
 await rpc('set_staff_permission',[branch,f.cashier,'sessions_control',true]);await actor(f.cashier);assert.equal(await rpc('has_lounge_permission',[branch,'sessions_control']),true);tests.push('authorized second-branch grant works');
 await c.query('RESET ROLE');await c.query('SAVEPOINT revoke');await c.query('DELETE FROM public.lounge_staff WHERE lounge_id=$1 AND user_id=$2',[branch,f.cashier]);await actor(f.cashier);assert.equal(await rpc('has_lounge_permission',[branch,'sessions_control']),false);assert.equal(await rpc('has_lounge_permission',[f.lounge,'sessions_control']),true);await c.query('ROLLBACK TO SAVEPOINT revoke');tests.push('revoked secondary membership loses access without affecting primary branch');
 for(const [label,statement] of [['inactive profile','UPDATE public.profiles SET is_active=false WHERE id=$1'],['blocked profile','UPDATE public.profiles SET is_banned=true WHERE id=$1'],['Auth ban',"UPDATE auth.users SET banned_until=now()+interval '1 day' WHERE id=$1"],['deleted Auth identity','UPDATE auth.users SET deleted_at=now() WHERE id=$1']]){
  await c.query('RESET ROLE');await c.query('SAVEPOINT blocked');await c.query(statement,[f.cashier]);await actor(f.cashier);for(const lounge of [f.lounge,branch])assert.equal(await rpc('has_lounge_permission',[lounge,'sessions_control']),false);await c.query('ROLLBACK TO SAVEPOINT blocked');tests.push(label+' rejects both branches');
 }
 await actor(null);await denied('missing authenticated identity denied',()=>rpc('get_my_permissions',[branch]),'28000');
 await actor(f.cashier);await denied('direct permission table DML remains denied',()=>c.query("UPDATE public.staff_permissions SET is_enabled=true WHERE user_id=$1",[f.cashier]));
 await c.query('ROLLBACK');
 if(mode==='--apply-local-reviewed'){await c.query(sql);}
 await writeFile(report,JSON.stringify({environment:status.API_URL,tests,passed:tests.length,migration,sha256:createHash('sha256').update(sql).digest('hex'),appliedLocally:mode==='--apply-local-reviewed',evidence:'Real isolated PostgreSQL authenticated roles; all synthetic fixture changes rolled back; no hosted or UI acceptance'},null,2));console.log(tests.length+' branch authorization groups passed');
}catch(e){await c.query('ROLLBACK');console.error('Branch permission test failed: '+e.code+' '+e.message);process.exitCode=1;}finally{await c.end();}
