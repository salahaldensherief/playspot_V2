// Applies only the two reviewed activity drafts to the explicitly isolated stack.
// Does not write Supabase migration history or execute a hosted CLI command.
import assert from 'node:assert/strict';
import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {createHash} from 'node:crypto';
const [directory,report,flag]=process.argv.slice(2);
if(!directory||!report||flag!=='--apply-local-reviewed')throw Error('Explicit --apply-local-reviewed required');
const require=createRequire(resolve(process.env.PLAYSPOT_TEST_RUNTIME??'supabase/tests/runtime','package.json'));
const {Client}=require('pg');
const status=JSON.parse(await readFile(resolve(directory,'status.json'),'utf8'));
const url=new URL(status.DB_URL);
assert.equal(status.API_URL,'http://127.0.0.1:56821');assert.equal(url.protocol,'postgresql:');assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const c=new Client({connectionString:status.DB_URL});await c.connect();
try{
 assert.match((await c.query('SHOW server_version')).rows[0].server_version,/^17\.11/);
 assert.equal((await c.query("SELECT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1') ok")).rows[0].ok,true);
 assert.equal((await c.query("SELECT to_regclass('private.room_activity_rate_settings') existing")).rows[0].existing,null,'Existing activity configuration must be reviewed, never replayed');
 const migrations=[];await c.query('BEGIN');
 for(const name of ['20261101150330_room_activity_rate_configuration.sql','20261101154501_activity_booking_price_contract.sql']){
  const sql=await readFile(new URL('../../supabase/migrations/'+name,import.meta.url),'utf8');
  await c.query(sql.replace(/^BEGIN;\r?$/m,'').replace(/^COMMIT;\r?$/m,''));
  migrations.push({name,sha256:createHash('sha256').update(sql).digest('hex')});
 }
 await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');
 await writeFile(report,JSON.stringify({environment:status.API_URL,postgres:'17.11',migrations,appliedLocally:true,hosted:false,migrationLedgerChanged:false},null,2));
 console.log('Two reviewed activity changes committed to the isolated local database only.');
}catch(e){await c.query('ROLLBACK');console.error('Local apply failed: '+e.message);process.exitCode=1;}finally{await c.end();}
