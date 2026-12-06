// Read-only, loopback-only readiness. Optional existing synthetic Auth and private export.
import assert from 'node:assert/strict';
import {readFile, writeFile} from 'node:fs/promises';
import {createHash} from 'node:crypto';
import {createRequire} from 'node:module';
import {execFileSync} from 'node:child_process';
import {resolve} from 'node:path';
import {fileURLToPath} from 'node:url';

const root = fileURLToPath(new URL('../..', import.meta.url));
const args = Object.fromEntries(process.argv.slice(2).reduce((out, value, index, all) => {
  if (index % 2 === 0) {
    assert.ok(['--package','--dashboard','--private','--report','--accounts-file'].includes(value));
    assert.ok(all[index + 1] && !all[index + 1].startsWith('--'));
    out.push([value, all[index + 1]]);
  }
  return out;
}, []));
const mobile = 'fbd5b271c9fa34a2fa2b2b89e3c9fc2dd212a6f2';
const backend = 'a92e9c53f082a011ef6331b4302978878f1d986c';
const dashboard = '139ef002f5bdaf407c61962bc51591f8a68b9310';
const delivery = resolve(args['--package']);
const load = async path => JSON.parse((await readFile(path, 'utf8')).replace(/^\uFEFF/, ''));
const git = (dir, ...parameters) => execFileSync('git', ['-C', dir, ...parameters], {encoding:'utf8', stdio:['ignore','pipe','pipe']});
const compiledPaths = ['lib','android','assets','web','pubspec.yaml','pubspec.lock'];
assert.equal(git(root, 'diff', mobile, '--', ...compiledPaths).trim(), '', 'Mobile runtime differs from frozen RC');
assert.equal(git(root, 'diff', mobile, '--', 'tooling/local-supabase/local-web-server.mjs').trim(), '', 'Preserve changed server: frozen launcher source differs');
assert.equal(git(args['--dashboard'], 'diff', dashboard, '--', ...compiledPaths).trim(), '', 'Dashboard runtime differs from frozen RC');
const evidence = 'docs/audits/evidence/dev-consolidation-20261031/';
const android = JSON.parse(git(root, 'show', '1b615a04:' + evidence + 'activity-final-local-rc-android-20261102.json'));
const web = JSON.parse(git(root, 'show', '1b615a04:' + evidence + 'activity-final-local-rc-web-20261102.json'));
const files = [...android.artifacts, ...web.map(w => ({name:w.archive,sha256:w.sha256,bytes:w.bytes}))];
for (const file of files) {
  const content = await readFile(resolve(delivery, file.name));
  assert.equal(content.length, file.bytes, 'Artifact size differs: ' + file.name);
  assert.equal(createHash('sha256').update(content).digest('hex'), file.sha256, 'Artifact hash differs: ' + file.name);
}
const status = await load(resolve(args['--private'], 'status.json'));
assert.equal(status.API_URL, 'http://127.0.0.1:56821');
const dbUrl = new URL(status.DB_URL);
assert.equal(dbUrl.hostname, '127.0.0.1'); assert.equal(dbUrl.port, '56822');
const require = createRequire(resolve(root, '../dev-consolidation-mobile-20261031/supabase/tests/runtime/package.json'));
const {Client} = require('pg');
const db = new Client({connectionString:status.DB_URL,connectionTimeoutMillis:5000});
const fixtures = await Promise.all(['business-fixture.json','activity-client-input.json','no-deposit-client-input.json'].map(n=>load(resolve(args['--private'],n))));
let lounges, rooms, activities;
await db.connect();
try {
  await db.query('BEGIN READ ONLY');
  assert.equal((await db.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n, '1');
  assert.match((await db.query('SHOW server_version')).rows[0].server_version, /^17\.11/);
  const sql = git(root,'show',backend + ':supabase/migrations/20261102211000_activity_discovery_selection_context.sql');
  const bodies = [...sql.matchAll(/AS \$body\$([\s\S]*?)\$body\$/g)].map(m=>m[1].replace(/\r/g,'').trim());
  assert.equal(bodies.length,2);
  for (const [index, signature] of ['public.get_lounge_activity_discovery_context(uuid,uuid[],text)','public.get_lounge_activity_starting_price(uuid,uuid[],text)'].entries()) {
    const row = (await db.query('SELECT prosrc,prosecdef FROM pg_proc WHERE oid=$1::regprocedure',[signature])).rows[0];
    assert.equal(row.prosecdef,false); assert.equal(row.prosrc.replace(/\r/g,'').trim(),bodies[index], 'Installed function differs from reviewed source');
  }
  const discovery = (await db.query("SELECT pg_get_functiondef('public.discover_lounges(numeric,numeric,text,text,uuid[],text,boolean,integer,integer)'::regprocedure) body")).rows[0].body;
  assert.ok(discovery.includes('discovery_activity_ids') && discovery.includes('get_lounge_activity_discovery_context'));
  lounges = (await db.query('SELECT id,name,name_ar,name_en,require_deposit_for_future,future_deposit_percentage,allow_cash_payment FROM public.lounges WHERE id=ANY($1)',[fixtures.map(f=>f.lounge)])).rows;
  rooms = (await db.query('SELECT id,lounge_id,name,hourly_rate_single FROM public.rooms WHERE id=ANY($1)',[fixtures.map(f=>f.room)])).rows;
  activities = (await db.query('SELECT ra.room_id,a.label,a.name,COALESCE(s.mode,\'unified\') mode,p.hourly_rate_minor,COALESCE(p.enabled,true) enabled FROM public.room_activities ra JOIN public.activity_types a ON a.id=ra.activity_type_id LEFT JOIN private.room_activity_rates p ON p.room_id=ra.room_id AND p.activity_id=a.id LEFT JOIN private.room_activity_rate_settings s ON s.room_id=ra.room_id WHERE ra.room_id=ANY($1)',[fixtures.map(f=>f.room)])).rows;
} finally { await db.query('ROLLBACK').catch(()=>{}); await db.end(); }
const authenticated = [];
if (args['--accounts-file']) {
  assert.equal(resolve(args['--accounts-file']).toLowerCase(),resolve('D:/PlaySpotIsolated20261030/owner-rc-access-20261102/LOCAL-RC-TEST-ACCOUNTS.txt').toLowerCase(), 'Use only the protected owner directory outside Git');
  const accounts = await load(resolve(args['--private'],'accounts.json'));
  accounts.push({...await load(resolve(args['--private'],'activity-client-account.json')),persona:'cashier_deposit_branch'});
  for (const account of accounts) {
    assert.ok(account.email.endsWith('@example.invalid') && account.password);
    const response = await fetch(status.API_URL + '/auth/v1/token?grant_type=password',{
      method:'POST',redirect:'error',signal:AbortSignal.timeout(10000),
      headers:{apikey:status.ANON_KEY,'Content-Type':'application/json'},
      body:JSON.stringify({email:account.email,password:account.password}),
    });
    assert.equal(response.status,200,'Existing synthetic Auth failed: ' + account.persona);
    assert.equal((await response.json()).user.id,account.id,'Existing synthetic identity mismatch');
    authenticated.push(account.persona);
  }
  const content = ['PLAYSPOT - PRIVATE SYNTHETIC RC ACCOUNTS','Only http://127.0.0.1:56821. No real funds. Never use on hosted systems.','Customer: Mobile 51752. Owner/Cashiers: Dashboard 51751.',
    ...accounts.map(a=>`\nRole: ${a.persona}\nEmail: ${a.email}\nPassword: ${a.password}`),
    '\nowner: all synthetic lounges. cashier: LOCAL SYNTHETIC DEV / SYNTHETIC NO DEPOSIT CLIENTS.',
    'cashier_deposit_branch: SYNTHETIC ACTIVITY CLIENT ACCEPTANCE. Customer profile role=user.',
    'Do not share screenshots of this file or paste these passwords into chat.',''].join('\r\n');
  try { await writeFile(args['--accounts-file'],content,{flag:'wx',mode:0o600}); }
  catch(error) { if(error.code!=='EEXIST')throw error; assert.equal(await readFile(args['--accounts-file'],'utf8'),content,'Preserve existing account file: contents changed'); }
}
const report = {source:{mobile,backend,dashboard},artifacts:files.map(f=>({name:f.name,sha256:f.sha256})),
  api:status.API_URL,postgres:'17.11',syntheticMarker:true,reviewedDiscoveryBodiesMatch:true,
  databaseVerification:'Focused read-only identity/function/scenario check; not full catalog revalidation',
  authenticatedRoles:authenticated,lounges,rooms,activities,financialWrites:false,manualUIAcceptance:'PENDING'};
if(args['--report'])await writeFile(args['--report'],JSON.stringify(report,null,2)+'\n');
console.log('Frozen RC artifacts/source and local backend checks passed. Existing synthetic Auth checked: ' + authenticated.length + '. No financial writes; credentials suppressed.');
