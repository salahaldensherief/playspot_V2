import {readFile,writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const require=createRequire(new URL('../../supabase/tests/runtime/package.json',import.meta.url));
const {Client}=require('pg');
const [directory,report]=process.argv.slice(2);
const status=JSON.parse(await readFile(resolve(directory,'status.json'),'utf8'));
assert.equal(status.API_URL,'http://127.0.0.1:56821');
const url=new URL(status.DB_URL);assert.equal(url.hostname,'127.0.0.1');assert.equal(url.port,'56822');
const sql=(await readFile(new URL('bootstrap-storage.sql',import.meta.url),'utf8')).replaceAll('\r\n','\n');
const c=new Client({connectionString:status.DB_URL});await c.connect();
try{
 await c.query('BEGIN');
 await c.query(sql);
 const bucket=(await c.query("SELECT id,public,file_size_limit,allowed_mime_types FROM storage.buckets")).rows;
 const policies=(await c.query("SELECT policyname,cmd,roles FROM pg_policies WHERE schemaname='storage' AND tablename='objects' ORDER BY policyname")).rows;
 assert.equal(bucket.length,1);assert.equal(bucket[0].public,false);assert.equal(policies.length,3);
 await c.query('COMMIT');
 await writeFile(report,JSON.stringify({environment:status.API_URL,sourceSha256:createHash('sha256').update(sql).digest('hex'),bucket,policies,limitation:'Local-only initialization; API authorization tests required; no hosted migration or legacy-policy replay'},null,2));
 console.log('Empty managed Storage initialized atomically with private receipt bucket and three scoped policies.');
}catch(error){await c.query('ROLLBACK');console.error('Local Storage bootstrap rejected: '+error.message);process.exitCode=1;}finally{await c.end();}
