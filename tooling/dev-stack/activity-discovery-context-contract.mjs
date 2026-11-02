// Guarded isolated-only discovery regression. Fixtures always roll back.
import assert from 'node:assert/strict';
import {readFile, writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {randomUUID, createHash} from 'node:crypto';

const [directory, report, mode] = process.argv.slice(2);
assert.ok(['--review-change', '--installed-local', '--apply-reviewed-only'].includes(mode));
const load = async name => JSON.parse(await readFile(resolve(directory, name), 'utf8'));
const status = await load('status.json'), f = await load('business-fixture.json');
assert.equal(status.API_URL, 'http://127.0.0.1:56821');
const url = new URL(status.DB_URL);
assert.equal(url.hostname, '127.0.0.1'); assert.equal(url.port, '56822');
const require = createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME, 'package.json'));
const {Client} = require('pg'), db = new Client({connectionString: status.DB_URL});
const name = '20261102211000_activity_discovery_selection_context.sql';
const sql = await readFile(new URL('../../supabase/migrations/' + name, import.meta.url), 'utf8');
const sha256 = createHash('sha256').update(sql).digest('hex');
const tests = [];
async function actor(id) {
  await db.query('RESET ROLE');
  await db.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",
    [id ?? '', JSON.stringify({sub: id ?? '', role: id ? 'authenticated' : 'anon'})]);
  await db.query(id ? 'SET LOCAL ROLE authenticated' : 'SET LOCAL ROLE anon');
}
const context = async (ids, query) => (await db.query(
  'SELECT public.get_lounge_activity_discovery_context($1,$2,$3) value', [f.lounge, ids, query])).rows[0].value;
const discovery = async (ids, query) => (await db.query(
  "SELECT public.discover_lounges(NULL,NULL,NULL,$1,$2,'nearest',false,100,0) value", [query, ids]
)).rows[0].value.find(l => l.id === f.lounge);
await db.connect();
try {
  assert.equal((await db.query("SELECT count(*) n FROM private.local_development_environment WHERE environment='synthetic-only-v1'")).rows[0].n, '1');
  assert.match((await db.query('SHOW server_version')).rows[0].server_version, /^17\.11/);
  if (mode === '--apply-reviewed-only') {
    assert.equal((await db.query("SELECT to_regprocedure('public.get_lounge_activity_discovery_context(uuid,uuid[],text)') value")).rows[0].value, null);
    await db.query(sql);
    await db.query("NOTIFY pgrst,'reload schema'");
    await writeFile(report, JSON.stringify({environment: 'isolated synthetic loopback only', migration: name, sha256, applied: true, hosted: false}, null, 2));
    console.log('Applied only reviewed discovery metadata migration to isolated local stack');
  } else {
    await db.query('BEGIN');
    const cards = randomUUID(), game = randomUUID(), room = randomUUID(), other = randomUUID();
    const suffix = randomUUID().slice(0, 8), query = 'syntheticgame' + suffix;
    await db.query("INSERT INTO public.activity_types(id,name,label,category) VALUES($1,'syntheticcards'||$3,'ورق تجريبي '||$3,'tabletop'),($2,$4,'لعبة تجريبية '||$3,'gaming')", [cards, game, suffix, query]);
    await db.query("INSERT INTO public.rooms(id,lounge_id,name,hourly_rate_single,hourly_rate_multi,is_active,is_available,status,device_type) VALUES($1,$3,'SYNTHETIC DISCOVERY SHARED',100,120,true,true,'available','PS5'),($2,$3,'SYNTHETIC DISCOVERY GAME',90,90,true,true,'available','PS5')", [room, other, f.lounge]);
    await db.query('INSERT INTO public.room_activities(room_id,activity_type_id) VALUES($1,$3),($1,$4),($2,$4)', [room, other, cards, game]);
    await actor(f.owner);
    const rates = [{activity_id: cards, enabled: true, hourly_rate_minor: 6000}, {activity_id: game, enabled: true, hourly_rate_minor: 8000}];
    await db.query("SELECT public.configure_room_activity_rates($1,'mixed',$2::jsonb)", [room, JSON.stringify(rates)]);
    const before = mode === '--review-change' ? await discovery([cards], null) : null;
    await db.query('RESET ROLE');
    if (mode === '--review-change') await db.query(sql.replace(/^BEGIN;\r?$/m, '').replace(/^COMMIT;\r?$/m, ''));
    await actor(f.customer);
    let value = await context([cards], null);
    assert.equal(Number(value.starting_price), 60); assert.deepEqual(value.activity_ids, [cards]);
    tests.push('activity category: canonical60 and only assigned enabled Cards ID');
    const actual = await discovery([cards], null);
    assert.deepEqual(actual.discovery_activity_ids, [cards]); assert.equal(Number(actual.price_per_hour), 60);
    if (before) { const {discovery_activity_ids, ...legacy} = actual; assert.deepEqual(legacy, before); }
    tests.push('discover_lounges additive metadata; original fields/order/filter/prices unchanged');
    value = await context(null, query);
    assert.equal(Number(value.starting_price), 80); assert.deepEqual(value.activity_ids, [game]);
    assert.deepEqual((await discovery(null, query)).discovery_activity_ids, [game]);
    tests.push('game text search returns server-matched game ID and effective80');
    value = await context(null, 'ورق تجريبي ' + suffix);
    assert.deepEqual(value.activity_ids, [cards]);
    tests.push('Arabic activity search retains canonical ID across locale');
    value = await context([cards, game], null);
    assert.deepEqual(new Set(value.activity_ids), new Set([cards, game]));
    assert.equal(Number(value.starting_price), 60);
    tests.push('multi-category OR context deduplicates activities across rooms');
    assert.deepEqual((await context([cards], query)).activity_ids, []);
    assert.equal(await discovery([cards], query), undefined);
    tests.push('category and game-text intersection cannot advertise unrelated rooms');
    assert.equal((await context(null, null)).activity_ids, null);
    const loungeName = (await db.query('SELECT name_ar,name_en,name FROM public.lounges WHERE id=$1', [f.lounge])).rows[0];
    assert.equal((await context(null, loungeName.name_ar || loungeName.name_en || loungeName.name)).activity_ids, null);
    tests.push('unfiltered and bilingual lounge-name browsing do not impose activity selection');
    await actor(f.owner);
    rates[0].enabled = false;
    await db.query("SELECT public.configure_room_activity_rates($1,'mixed',$2::jsonb)", [room, JSON.stringify(rates)]);
    await actor(f.customer);
    assert.deepEqual((await context([cards], null)).activity_ids, []);
    assert.equal(await discovery([cards], null), undefined);
    tests.push('owner-disabled activity yields no discoverable selection');
    const security = (await db.query("SELECT prosecdef,proconfig FROM pg_proc WHERE oid='public.get_lounge_activity_discovery_context(uuid,uuid[],text)'::regprocedure")).rows[0];
    assert.equal(security.prosecdef, false); assert.ok(security.proconfig.includes('search_path=""'));
    assert.equal((await db.query("SELECT has_function_privilege('anon','public.get_lounge_activity_discovery_context(uuid,uuid[],text)','EXECUTE') value")).rows[0].value, true);
    tests.push('discovery retains anon execute grant, invoker/RLS and empty search_path');
    await db.query('RESET ROLE');
    await db.query('UPDATE public.lounges SET is_active=false WHERE id=$1', [f.lounge]);
    await actor(f.customer); assert.equal(await context(null, query), null);
    tests.push('inactive lounge context is hidden');
    await db.query('ROLLBACK');
    await writeFile(report, JSON.stringify({environment: 'isolated synthetic PostgreSQL17.11', mode, migration: name, sha256, groups: tests.length, tests, fixturesRolledBack: true, uiAcceptance: false}, null, 2));
    console.log(tests.length + ' activity discovery context groups passed; fixtures rolled back');
  }
} catch (error) {
  await db.query('ROLLBACK').catch(() => {});
  console.error('Discovery context verification failed after ' + tests.length + ' groups: ' + (error.code ?? error.name) + ': ' + error.message);
  process.exitCode = 1;
} finally { await db.end(); }
