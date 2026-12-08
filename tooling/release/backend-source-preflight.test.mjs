import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {inspectMigrationDirectory,inspectBackendSource} from './backend-source-preflight.mjs';
import {fileURLToPath} from 'node:url';

test('distinct contracts with one version are blocked even without overlapping function names',async(t)=>{
 const root=await mkdtemp(join(tmpdir(),'playspot-migration-source-'));
 t.after(()=>rm(root,{recursive:true,force:true}));
 await writeFile(join(root,'20260927000010_holds.sql'),'CREATE FUNCTION public.acquire_booking_hold() RETURNS void AS $$ $$ LANGUAGE sql;\r\n');
 await writeFile(join(root,'20260927000010_referrals.sql'),'CREATE FUNCTION public.claim_referral_code() RETURNS void AS $$ $$ LANGUAGE sql;\n');
 const result=await inspectMigrationDirectory(root);
 assert.equal(result.collisions.length,1);
 assert.deepEqual(result.collisions[0].sharedFunctionNameHints,[]);
 assert.equal(result.collisions[0].files.length,2);
});
test('unique versions retain fingerprints and malformed SQL filenames are reported',async(t)=>{
 const root=await mkdtemp(join(tmpdir(),'playspot-migration-source-'));
 t.after(()=>rm(root,{recursive:true,force:true}));
 await writeFile(join(root,'20261101000001_forward.sql'),'SELECT 1;\r\n');
 const first=await inspectMigrationDirectory(root);
 await writeFile(join(root,'20261101000001_forward.sql'),'SELECT 1;\n');
 assert.equal((await inspectMigrationDirectory(root)).files[0].normalizedSha256,first.files[0].normalizedSha256);
 await writeFile(join(root,'unversioned.sql'),'SELECT 2;');
 const result=await inspectMigrationDirectory(root);
 assert.deepEqual(result.collisions,[]);
 assert.deepEqual(result.invalidNames,['unversioned.sql']);
});
test('actual source comparison never equates Git additions with hosted missing migrations',async()=>{
 const root=fileURLToPath(new URL('../../',import.meta.url));
 const result=await inspectBackendSource(root,'34e0366ee1e7e5158e41db1ace715efc7b30c1e9');
 assert.equal(result.addedFileCount,result.addedFiles.length);
 assert.ok(result.addedFiles.some(file=>file.file==='20261027150000_manual_refund_reversal_accounting.sql'));
 assert.deepEqual(result.collisions.map(group=>group.version),['20260927000010','20261021120000']);
 assert.equal(result.releaseReady,false);
 assert.equal(result.rawDirectoryReplayAllowed,false);
 assert.equal(result.hostedCompatibility,'UNKNOWN');
});
