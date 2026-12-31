#!/usr/bin/env node
/* G.3 offline release builder. No network, no deploy, no SQL execution.
 * Input: private exports v43.ts, delivery.ts, desc.html, admin-v2.html,
 * admin-live.js. Output MUST be a new directory outside any Git checkout.
 */
'use strict';
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
const files={'pasalochevere-access/index.ts':'v43.ts','pasalochevere-digital-delivery/index.ts':'delivery.ts','descargas/index.html':'desc.html'};
function applyExact(sources,patch){
 let name='',hunks=[],cur=null;
 for(const line of patch.split('\n')){
  if(line.startsWith('--- a/')){name=line.slice(6);if(!Object.hasOwn(files,name))throw Error('Unexpected path');cur=null;}
  else if(line.startsWith('+++ b/')){if(line.slice(6)!==name)throw Error('Unexpected target');}
  else if(line.startsWith('@@')){const m=line.match(/^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@/);if(!m)throw Error('Invalid hunk');cur={name,start:Number(m[1]),oldCount:Number(m[2]??1),newCount:Number(m[4]??1),old:[],next:[]};hunks.push(cur);}
  else if(cur&&line.startsWith(' ')){cur.old.push(line.slice(1));cur.next.push(line.slice(1));}
  else if(cur&&line.startsWith('-'))cur.old.push(line.slice(1));
  else if(cur&&line.startsWith('+'))cur.next.push(line.slice(1));
  else if(line.trim())throw Error('Unsupported patch line');
 }
 const out={};
 for(const [name,src] of Object.entries(sources)){
  let lines=src.split('\n'),used=0;
  const matches=hunks.filter(h=>h.name===name).sort((a,b)=>b.start-a.start);
  let upper=Infinity;
  for(const h of matches){
   if(h.old.length!==h.oldCount||h.next.length!==h.newCount||h.start<1||h.start+h.old.length>upper)throw Error('Malformed/overlapping hunk');
   if(JSON.stringify(lines.slice(h.start-1,h.start-1+h.old.length))!==JSON.stringify(h.old))throw Error('BASE DRIFT: '+name);
   lines.splice(h.start-1,h.old.length,...h.next);upper=h.start;used++;
  }
  if(!used)throw Error('Missing patch: '+name);
  out[name]=lines.join('\n');
 }
 const keep=['pc_bmk05_activate','pc_bmk05_register_device','pc_tp_register_device'];
 const key='pasalochevere-access/index.ts';
 for(const k of keep){const hits=s=>s.split('\n').filter(l=>l.includes(k));if(!hits(sources[key]).length||JSON.stringify(hits(sources[key]))!==JSON.stringify(hits(out[key])))throw Error('Special route changed: '+k);}
 return out;
}
function outsideGit(p){for(let x=p;;x=path.dirname(x)){if(fs.existsSync(path.join(x,'.git')))throw Error('Private output cannot be in a Git checkout');if(x===path.dirname(x))break;}}
function main(){
 const [input,target]=process.argv.slice(2);
 if(!input||!target)throw Error('Usage: node prepare-release.cjs PRIVATE_EXPORTS NEW_PRIVATE_OUTPUT');
 const base=path.join(__dirname,'../g1'),out=path.resolve(target);
 if(fs.existsSync(out))throw Error('Output already exists; never overwrite a rollback bundle');
 outsideGit(fs.realpathSync(path.dirname(out)));
 const expected=Object.fromEntries(fs.readFileSync(path.join(base,'bases.sha256'),'utf8').trim().split(/\r?\n/).map(l=>{const m=l.match(/^([a-f0-9]{64})\s+(\S+)$/);if(!m)throw Error('Invalid manifest');return [m[2],m[1]];}));
 const original={};
 for(const [dest,name] of Object.entries(files)){const bytes=fs.readFileSync(path.join(input,name));if(sha(bytes)!==expected[name])throw Error('SHA mismatch: '+name);original[dest]=bytes;}
 const admin=fs.readFileSync(path.join(base,'admin.js'));if(sha(admin)!==expected['admin-candidate.js'])throw Error('Candidate admin SHA mismatch');
 original['admin-licencias/v2.html']=fs.readFileSync(path.join(input,'admin-v2.html'));
 original['admin-licencias/pc-easy-01f.js']=fs.readFileSync(path.join(input,'admin-live.js'));
 if(sha(original['admin-licencias/v2.html'])!==expected['admin-v2.html']||sha(original['admin-licencias/pc-easy-01f.js'])!==expected['admin.js'])throw Error('Live admin SHA mismatch');
 const patch=fs.readFileSync(path.join(base,'servidores.patch'),'utf8');
 const patched=applyExact(Object.fromEntries(Object.entries(files).map(([dest])=>[dest,original[dest].toString('utf8')])),patch);
 const html=original['admin-licencias/v2.html'].toString('utf8'),tag=/<script src="\.\/pc-easy-01f\.js\?v=[^"]+"><\/script>/g;
 if((html.match(tag)||[]).length!==1)throw Error('Admin loader drift');
 patched['admin-licencias/v2.html']=html.replace(tag,'<script src="./pc-easy-01f.js?v=g3-'+sha(admin).slice(0,12)+'"></script>');
 patched['admin-licencias/pc-easy-01f.js']=admin;
 const manifest={status:'PREPARED_ONLY_NOT_DEPLOYED',commercialEnabled:false,original:{},candidate:{}};
 fs.mkdirSync(out,{mode:0o700});
 function write(rel,data){const dest=path.join(out,rel);fs.mkdirSync(path.dirname(dest),{recursive:true,mode:0o700});fs.writeFileSync(dest,data,{flag:'wx',mode:0o600});return sha(data);}
 for(const [name,bytes] of Object.entries(original))manifest.original[name]=write('rollback/'+name,bytes);
 for(const [name,bytes] of Object.entries(patched))manifest.candidate[name]=write('candidate/'+name,bytes);
 for(const name of ['integracion.sql','detener.sql'])write('sql/'+name,fs.readFileSync(path.join(base,name)));
 write('manifest.json',JSON.stringify(manifest,null,2)+'\n');
 console.log('PREPARED ONLY: five candidate files and exact originals; no sale authorization or deployment executed');
}
if(require.main===module)main();
module.exports={applyExact};
