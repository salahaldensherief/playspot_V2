// Offline source evidence only: no database, CLI, credentials or network access.
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {readdir,readFile,realpath,writeFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';

export async function inspectMigrationDirectory(directory){
 const files=[];
 for(const name of (await readdir(directory)).filter(name=>name.endsWith('.sql')).sort()){
  const sql=(await readFile(resolve(directory,name),'utf8')).replace(/\r\n/g,'\n');
  const match=/^(\d{14})_(.+)\.sql$/.exec(name);
  // Declaration hints are not a SQL parser, effective catalog or dependency proof.
  const functions=[...sql.matchAll(/CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+([\w.]+)\s*\(/gi)].map(match=>match[1]);
  files.push({file:name,version:match?.[1]??null,normalizedSha256:createHash('sha256').update(sql).digest('hex'),functionDeclarationHints:[...new Set(functions)]});
 }
 const versions=new Map();
 for(const file of files){if(file.version){const group=versions.get(file.version)??[];group.push(file);versions.set(file.version,group);}}
 const collisions=[...versions].filter(([,group])=>group.length>1).map(([version,group])=>({version,files:group.map(file=>file.file),sharedFunctionNameHints:group[0].functionDeclarationHints.filter(name=>group.slice(1).some(file=>file.functionDeclarationHints.includes(name)))}));
 return {files,collisions,invalidNames:files.filter(file=>!file.version).map(file=>file.file)};
}

export async function inspectBackendSource(root,baseRef){
 const git=(...args)=>execFileSync('git',['-C',root,...args],{encoding:'utf8'}).trim();
 const head=git('rev-parse','HEAD'),base=git('rev-parse','--verify',`${baseRef}^{commit}`);
 const inventory=await inspectMigrationDirectory(resolve(root,'supabase/migrations'));
 const changes=git('diff','--name-status','--no-renames',base,head,'--','supabase/migrations').split('\n').filter(Boolean).map(line=>{const [status,path]=line.split('\t');return {status,path};});
 const added=new Set(changes.filter(change=>change.status==='A').map(change=>change.path.split('/').at(-1)));
 return {schemaVersion:1,evidence:'OFFLINE SOURCE ONLY; not a hosted migration ledger or apply manifest',sourceHead:head,comparisonBase:base,
  hostedCompatibility:'UNKNOWN',releaseReady:false,rawDirectoryReplayAllowed:false,
  blockers:[...(inventory.collisions.length?['DUPLICATE_MIGRATION_VERSIONS']:[]),...(inventory.invalidNames.length?['INVALID_MIGRATION_NAMES']:[]),'NO_VERIFIED_HOSTED_BASELINE_OR_RECOVERY'],
  addedFileCount:added.size,changes,...inventory,addedFiles:inventory.files.filter(file=>added.has(file.file))};
}

if(process.argv[1]&&import.meta.url===pathToFileURL(await realpath(resolve(process.argv[1]))).href){
 const args=process.argv.slice(2),root=args[0],base=args[1],outputIndex=args.indexOf('--output');
 if(!root||!base||outputIndex>=0&&!args[outputIndex+1])throw new Error('Usage: backend-source-preflight.mjs REPOSITORY BASE_COMMIT [--output FILE] [--check]');
 const result=await inspectBackendSource(resolve(root),base);
 if(outputIndex>=0)await writeFile(resolve(args[outputIndex+1]),JSON.stringify(result,null,2)+'\n');
 console.log(JSON.stringify({sourceHead:result.sourceHead,comparisonBase:result.comparisonBase,addedFileCount:result.addedFileCount,collisions:result.collisions,invalidNames:result.invalidNames,releaseReady:false,blockers:result.blockers},null,2));
 // This mode is deliberately a release HOLD, even if duplicate filenames vanish.
 // Source-only evidence cannot authorize a hosted release.
 if(args.includes('--check'))process.exitCode=1;
}
