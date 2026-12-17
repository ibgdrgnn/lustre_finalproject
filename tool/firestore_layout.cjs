// One-off RefillRonda Firestore layout migration. Requires the signed-in
// Firebase CLI on Windows. Preview is read-only. Never log record contents.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const {spawnSync} = require('node:child_process');
const {isDeepStrictEqual: equal} = require('node:util');
const project = 'refillronda';
const base = 'projects/' + project + '/databases/(default)/documents';
const dir = path.join(process.env.LOCALAPPDATA, 'RefillRonda', 'Backups');
const lib = path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/');
const groups = ['customers','orders','bottleRecords','paymentProofs','subscriptions',
  'notificationReads','settings','products','auditLogs'];
const check = (test, error) => { if (!test) throw Error(error); };
const hash = data => crypto.createHash('sha256').update(data).digest('hex');
const from = d => d.name.slice(base.length + 1);
const field = (d,k) => d.fields?.[k]?.stringValue;
const str = s => ({stringValue:s});
let client;
async function connect() {
  check(!process.env.FIRESTORE_EMULATOR_HOST, 'Unset emulator host before accessing the project.');
  const auth = require(lib+'auth');
  const options={project, nonInteractive:true};
  auth.setActiveAccount(options,auth.getGlobalDefaultAccount());
  await require(lib+'requireAuth').requireAuth(options);
  const origin = require(lib+'api').firestoreOrigin();
  check(origin === 'https://firestore.googleapis.com', 'Unexpected Firestore host');
  client = new (require(lib+'apiv2').Client)({urlPrefix:origin, apiVersion:'v1'});
}
async function liveRules(){
  const rules=require(lib+'gcp/rules');
  const release=(await rules.listAllReleases(project)).find(r=>r.name==='projects/refillronda/releases/cloud.firestore');
  const files=await rules.getRulesetContent(release.rulesetName);
  check(files.length===1,'Unexpected ruleset');
  return files[0].content;
}
const post = async (suffix, data={}) => (await client.post('/'+base+suffix, data,
  {skipLog:{body:true,response:true}})).body;
async function getAll(transaction) {
  const roots=await post(':listCollectionIds',{pageSize:100});
  check(!roots.nextPageToken && roots.collectionIds.every(c=>groups.includes(c)), 'Unexpected root collection');
  const results = await Promise.all(groups.map(async collectionId => {
    const rows = await post(':runQuery',{transaction, structuredQuery:{from:[{collectionId,allDescendants:true}]}});
    return rows.map(row=>row.document).filter(Boolean);
  }));
  const docs = results.flat().sort((a,b)=>a.name.localeCompare(b.name));
  check(docs.length>0 && docs.length<=200,'Unexpected size');
  for (const d of docs) {
    check(d.name.startsWith(base+'/') && d.updateTime, 'Project or version mismatch');
    check(!JSON.stringify(d.fields).includes('"referenceValue":'), 'Inspect typed references before moving data');
  }
  return docs;
}
function protect(data, mode) {
  // Use Windows Data Protection in CurrentUser scope. No plaintext temp file.
  const script = '$ErrorActionPreference="Stop"; Add-Type -AssemblyName System.Security; '+
    '$x=[Convert]::FromBase64String([Console]::In.ReadToEnd()); '+
    '[Console]::Write([Convert]::ToBase64String([Security.Cryptography.ProtectedData]::'+
    mode+'($x,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)))';
  const proc = spawnSync(path.join(process.env.SystemRoot,'System32/WindowsPowerShell/v1.0/powershell.exe'),
    ['-NoProfile','-NonInteractive','-Command',script],{
      windowsHide:true, input:data.toString('base64'), maxBuffer:64*1024*1024
    });
  check(proc.status===0 && proc.stdout.length>0,'Windows backup protection failed');
  return Buffer.from(proc.stdout.toString().trim(),'base64');
}
function backup(snapshot) {
  fs.mkdirSync(dir,{recursive:true});
  const name = 'firestore-' + new Date().toISOString().replace(/[:.]/g,'-') + '.dpapi';
  const data=Buffer.from(JSON.stringify(snapshot));
  const file=path.join(dir,name);
  fs.writeFileSync(file,protect(data,'Protect'),{flag:'wx',flush:true});
  check(protect(fs.readFileSync(file),'Unprotect').equals(data),'Backup verification failed');
  console.log('Verified encrypted backup',file,hash(fs.readFileSync(file)));
  return name;
}
function restoreFile(name){
  check(/^firestore-[\dTZ-]+\.dpapi$/.test(name),'Invalid backup name');
  const snapshot=JSON.parse(protect(fs.readFileSync(path.join(dir,name)),'Unprotect'));
  check(snapshot.project===project && snapshot.docs.length>0,'Wrong backup');
  return snapshot;
}

const autoId = /^[a-zA-Z0-9]{20}$/;
const localTime = time => new Date(Date.parse(time)+8*3600000).toISOString();
const orderNumber = id => 'RR-'+id.slice(0,7).toUpperCase();
const customerCode = uid => {
  let code = 0;
  for (let i=0;i<uid.length;i++) code = (code*31+uid.charCodeAt(i))%1000000000;
  return 'CUST-'+String(code).padStart(9,'0');
};
const projectDoc = (p,fields) => ({name:base+'/'+p,fields});
const byPath = docs => new Map(docs.map(d=>[from(d),d]));
const type = d => from(d).split('/').at(-2);
const leaf = d => from(d).split('/').at(-1);
function unique(map, key, value) {
  check(!map.has(key) && ![...map.values()].includes(value), 'Duplicate identity, aborting');
  map.set(key,value);
}
function plan(docs) {
  const original = byPath(docs);
  const customers=new Map(), orders=new Map(), bottles=new Map();
  const numbers = new Set(), codes = new Set();
  for (const d of docs) {
    const id=leaf(d);
    switch(type(d)){
      case 'customers':
        unique(customers,id,customerCode(id));
        break;
      case 'orders': {
        const method=field(d,'fulfillmentMethod');
        check(['Delivery','Pickup'].includes(method),'Unrecognized fulfillment type');
        const day=localTime(d.fields.createdAt.timestampValue).slice(0,10);
        const prefix=id.slice(0,7).toUpperCase();
        check(!numbers.has(prefix),'Duplicate receipt code');
        numbers.add(prefix);
        const dest=prefix+'-Order-'+method+'-'+day;
        check(autoId.test(id) || /^[A-Z0-9]{7}-Order-(Pickup|Delivery)-\d{4}-\d{2}-\d{2}$/.test(id),'Unknown order format');
        unique(orders,id,autoId.test(id)?dest:id);
        break;
      }
      case 'bottleRecords': {
        const prefix=id.slice(0,10).toUpperCase();
        check(!codes.has(prefix),'Duplicate bottle code');
        codes.add(prefix);
        const dest=prefix+'-Bottle-'+orderNumber(field(d,'orderId'));
        check(autoId.test(id) || dest===id,'Unknown bottle format');
        unique(bottles,id,dest);
        break;
      }
      case 'products':
        check(!autoId.test(id),'Check new product references before migrating');
        break;
    }
  }
  const result=docs.map(d=>{
    const parts=from(d).split('/'), id=leaf(d), f=structuredClone(d.fields);
    const uid=parts[1], customer=customers.get(uid);
    const add=(key,value)=>{
      check(typeof value==='string' && value.length>0,'Missing label: '+key);
      check(!f[key]||f[key].stringValue===value,'Conflicting field: '+key);
      f[key]=str(value);
    };
    if(parts[0]==='customers' && parts[2]==='orders'){
      check(original.has(parts.slice(0,4).join('/')),'Orphan payment');
      add('orderNumber',orderNumber(parts[3]));
      parts[3]=orders.get(parts[3]);
    }
    switch(type(d)){
      case 'customers':
      case 'orders':
        add('customerCode',customer);
        break;
      case 'bottleRecords': {
        const old=field(d,'orderId');
        check(original.has('customers/'+uid+'/orders/'+old),'Orphan bottle');
        parts[3]=bottles.get(id);
        f.orderId=str(orders.get(old));
        if(id!==parts[3]) add('legacyBottleId',id);
        add('customerCode',customer);
        add('bottleCode','BTL-'+id.slice(0,10).toUpperCase());
        add('orderNumber',orderNumber(old));
        break;
      }
      case 'notificationReads':
        for (const v of Object.values(f)) {
          for(const item of v.arrayValue?.values||[]){
            const key=item.stringValue.split('/');
            const admin=parts[3]==='admin';
            const group=admin?key[0]:'orders', pos=admin?1:0;
            const map=group==='orders'?orders:group==='returns'?bottles:null;
            if(map?.has(key[pos])) key[pos]=map.get(key[pos]);
            item.stringValue=key.join('/');
          }
        }
        break;
      case 'auditLogs': {
        const area=field(d,'area'), target=field(d,'targetId');
        if (autoId.test(id)) {
          const stamp=localTime(f.createdAt.timestampValue).slice(0,19).replace('T','_').replaceAll(':','');
          const action=field(d,'action').toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-+|-+$/g,'');
          check(/^[a-z]+$/.test(area) && action,'Unexpected log category');
          parts[1]=[stamp,area,action,id.slice(0,8)].join('_');
        }
        const mapped=(area==='orders'||area==='refunds')?orders.get(target)
                     :area==='bottles'?bottles.get(target):null;
        if(mapped && mapped!==target){
          add('legacyTargetId',target);
          f.targetId=str(mapped);
        }
        if(area==='customers' && field(d,'subject')==='Customer '+target){
          add('legacySubject',field(d,'subject'));
          f.subject=str('Customer '+customerCode(target));
        }
        break;
      }
    }
    check(parts.every(Boolean),'Invalid destination');
    const dest=parts.join('/');
    check(dest===from(d)||!original.has(dest),'Existing destination');
    return projectDoc(dest,f);
  });
  check(byPath(result).size===docs.length,'Path collision');
  return result;
}

function diff(before,after,delta=0) {
  const orig=byPath(before), dest=byPath(after), writes=[];
  check(before.length+delta===after.length && dest.size===orig.size+delta,'Unexpected document counts');
  for (const d of after) {
    const old=orig.get(from(d));
    if(old && equal(old.fields,d.fields)) continue;
    writes.push({update:{name:d.name,fields:d.fields},
      currentDocument:old?{updateTime:old.updateTime}:{exists:false}});
  }
  for(const d of before) if(!dest.has(from(d))) {
    writes.push({delete:d.name,currentDocument:{updateTime:d.updateTime}});
  }
  check(writes.length<=450 && Buffer.byteLength(JSON.stringify(writes))<9000000,'Too large for one commit');
  return writes;
}
function compare(actual, expected, versions=false) {
  const current=byPath(actual);
  check(current.size===expected.length,'Record count changed');
  for(const doc of expected) {
    const found=current.get(from(doc));
    check(found && equal(found.fields,doc.fields) && (!versions || found.updateTime===doc.updateTime),
      'Data changed in '+type(doc)+'; review before continuing');
  }
}
function preview(docs){
  const next=plan(docs);
  compare(plan(next),next);
  const writes=diff(docs,next);
  console.log('Verified layout for',docs.length,'records.',writes.filter(w=>w.delete).length,'moves,',
    writes.filter(w=>w.update && w.currentDocument.updateTime).length,'in-place changes.');
  for(const c of groups){
    const items=next.filter(d=>type(d)===c);
    if(items.length) console.log(c,items.length,'moved',items.filter(d=>!byPath(docs).has(from(d))).length);
  }
  return next;
}

async function checkChildren(docs) {
  // A Firestore document move does not move its nested collections.
  for(const doc of docs){
    if(!['customers','orders','bottleRecords','paymentProofs','auditLogs','products'].includes(type(doc))) continue;
    const allowed=type(doc)==='customers'?['orders','subscriptions','bottleRecords','notificationReads']
      :type(doc)==='orders'?['paymentProofs']:[];
    const sub=await post('/'+from(doc)+':listCollectionIds',{pageSize:100});
    check(!sub.nextPageToken && (sub.collectionIds||[]).every(c=>allowed.includes(c)), 'Unexpected nested collection');
  }
}
async function apply(snapshot,undo,next,delta) {
  const expected=undo?next:snapshot.docs;
  const target=undo?snapshot.docs:next;
  const transaction=(await post(':beginTransaction')).transaction;
  let committed=false;
  try {
    const live=await getAll(transaction);
    compare(live,expected,!undo);
    const writes=diff(live,target,undo?-delta:delta);
    if(!writes.length) return;
    const result=await post(':commit',{transaction,writes});
    committed=true;
    console.log('Atomic commit completed',result.commitTime);
    compare(await getAll(),target);
    console.log('Verified every path and field after commit, including receipt bytes.');
  } finally {
    if(!committed) await post(':rollback',{transaction}).catch(()=>{});
  }
}
async function main(convert=preview,delta=0){
  const [mode,name]=process.argv.slice(2);
  if(mode==='backup'){
    await connect();
    const docs=await getAll();
    convert(docs);
    backup({project,docs,rules:await liveRules()});
    return;
  }
  check(['preview','verify','migrate','restore'].includes(mode),'Expected backup, preview, migrate, verify or restore');
  const snapshot=restoreFile(name);
  const next=convert(snapshot.docs);
  if(mode==='preview')return;
  await connect();
  check(await liveRules()===snapshot.rules,'Rules changed since the backup');
  const live=await getAll();
  if(mode==='verify'){
    compare(live,next);
    console.log('All records and links match the planned migration.');
    return;
  }
  await checkChildren(live);
  if(mode==='restore'){
    compare(live,next);
    backup({project,docs:live,rules:snapshot.rules});
  } else {
    compare(live,snapshot.docs,true);
  }
  await apply(snapshot,mode==='restore',next,delta);
}
module.exports={check,field,str,from,projectDoc,byPath,type,leaf,unique,groups,main,connect,getAll,liveRules,backup,restoreFile,project,compare,apply,checkChildren,post,hash,diff};
if(require.main===module) main().catch(e=>{
  console.error(e.message.slice(0,170));
  process.exitCode=1;
});
