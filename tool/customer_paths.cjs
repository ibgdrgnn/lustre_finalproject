// Re-key profiles and nested data. The Firebase Authentication accounts stay intact.
'use strict';
const fs=require('node:fs');
const {check,field,str,from,projectDoc,byPath,type,leaf,groups,connect,getAll,liveRules,
  backup,restoreFile,project,compare,apply,checkChildren,post,hash,diff}=require('./firestore_layout.cjs');
groups.push('sequences','customerLinks','adminAccounts');
const admin=fs.readFileSync('lib/core/admin_access.dart','utf8').match(/adminUid = '([^']+)'/)[1];
const rules=fs.readFileSync('firestore.rules','utf8');
const previous='dfedee69dfaf0d7909927a0e97abfc808ce7f83426a4445394e9a36ae173a17b';
function convert(docs) {
  const ids=new Map(), next=[], source=byPath(docs);
  const last=Number(source.get('sequences/customers').fields.last.integerValue);
  for(const d of docs.filter(d=>type(d)==='customers')){
    const uid=leaf(d), code=field(d,'customerCode');
    check(uid!==admin && !uid.startsWith('CUST-') && /^CUST-[0-9]{4,}$/.test(code)
      && Number(code.slice(5))<=last && !source.has('customers/'+code),'Unexpected customer path');
    ids.set(uid,code);
    next.push(projectDoc('customerLinks/'+uid,{customerCode:str(code)}));
  }
  check(ids.size===3 && last===3 && new Set(ids.values()).size===ids.size,'Check profile count and counters');
  let audit=0, moved=0;
  for(const d of docs){
    const parts=from(d).split('/'), fields=structuredClone(d.fields);
    check(!['customerLinks','adminAccounts'].includes(parts[0]),'Already migrated');
    if(parts[0]==='customers'){
      check(parts.length===2 || (parts.length===4 && ['bottleRecords','subscriptions','notificationReads','orders'].includes(parts[2]))
        || (parts.length===6 && parts[2]==='orders' && parts[4]==='paymentProofs'),'Unexpected nested path');
      if(parts[1]===admin){
        check(parts.slice(2).join('/')==='notificationReads/admin','Unexpected admin data');
        parts[0]='adminAccounts';
      } else {
        check(ids.has(parts[1]),'Unlinked data');
        parts[1]=ids.get(parts[1]);
        if(fields.customerCode)check(field(d,'customerCode')===parts[1],'Mismatched code');
      }
      moved++;
    } else if(type(d)==='auditLogs' && field(d,'area')==='customers'){
      const id=field(d,'targetId');
      if(ids.has(id)){ fields.targetId=str(ids.get(id)); audit++; }
      else check([...ids.values()].includes(id),'Unlinked audit target');
    }
    next.push(projectDoc(parts.join('/'),fields));
  }
  check(byPath(next).size===docs.length+ids.size,'Collision');
  // Prove the conversion can be inverted including all profile data and receipts.
  const reverse=new Map([...ids].map(([uid,id])=>[id,uid]));
  const restored=next.filter(d=>type(d)!=='customerLinks').map(d=>{
    const parts=from(d).split('/'), fields=structuredClone(d.fields);
    if(parts[0]==='customers')parts[1]=reverse.get(parts[1]);
    else if(parts[0]==='adminAccounts')parts[0]='customers';
    else if(type(d)==='auditLogs' && field(d,'area')==='customers'
        && ids.has(field(source.get(from(d)),'targetId')))fields.targetId=str(reverse.get(field(d,'targetId')));
    return projectDoc(parts.join('/'),fields);
  });
  compare(restored,docs);
  console.log('Round trip checked:',docs.length,'original,',next.length,'planned,',moved,'moved,',ids.size,'private links,',audit,'audit targets,',diff(docs,next,ids.size).length,'atomic writes');
  return next;
}
async function inspect(docs){
  await checkChildren(docs);
  const paths=[...docs.filter(d=>from(d).startsWith('customers/') && ['subscriptions','notificationReads'].includes(type(d))).map(from),
    'customers/'+admin,...docs.filter(d=>type(d)==='customers').map(d=>'customers/'+field(d,'customerCode'))];
  for(const p of paths){
    const resp=await post('/'+p+':listCollectionIds',{pageSize:100});
    check(!resp.nextPageToken && (resp.collectionIds||[]).every(c=>p==='customers/'+admin && c==='notificationReads'),'Unknown nested records');
  }
}
async function run(){
  const [mode,name]=process.argv.slice(2);
  if(mode==='backup'){
    await connect();
    const docs=await getAll(), current=await liveRules();
    check(hash(current)===previous,'Live rules mismatch');
    backup({project,docs,rules:current});
    convert(docs);
    return;
  }
  const snapshot=restoreFile(name), next=convert(snapshot.docs);
  check(hash(snapshot.rules)===previous,'Unexpected snapshot');
  if(mode==='preview')return;
  await connect();
  const live=await getAll(), current=await liveRules();
  if(mode==='verify'){
    compare(live,next);
    check(current===rules,'Check deployed rules');
    console.log('Live paths, contents, sign-in links and rules verified.');
    return;
  }
  if(mode==='restore'){
    check(current===rules,'Review rules before restore');
    compare(live,next);
    backup({project,docs:live,rules:current});
    await apply(snapshot,true,next,3);
    return;
  }
  check(['preflight','migrate'].includes(mode),'Unexpected operation');
  check(current===(mode==='preflight'?snapshot.rules:rules),'Live rules changed');
  compare(live,snapshot.docs,true);
  if(mode==='preflight')await inspect(live);
  else await apply(snapshot,false,next,3);
}
run().catch(e=>{console.error(e.message.slice(0,140));process.exitCode=1});