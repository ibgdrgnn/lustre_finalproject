// One-time conversion from the December readable IDs. Uses the encrypted
// snapshot, compare-and-swap writes and rollback in firestore_layout.cjs.
'use strict';
const {check,field,str,from,projectDoc,byPath,type,leaf,unique,groups,main} = require('./firestore_layout.cjs');
groups.push('sequences');
const int = n => ({integerValue:String(n)});
const code = (prefix,n) => prefix+'-'+String(n).padStart(4,'0');

function sequential(docs) {
  const original=byPath(docs);
  check(!docs.some(d=>type(d)==='sequences'), 'Already numbered; never reset counters');
  function assign(kind,key,prefix) {
    const ids=new Map();
    const items=docs.filter(d=>type(d)===kind);
    const date=d=>d.fields[key]?.timestampValue || d.createTime;
    check(items.every(d=>Number.isFinite(Date.parse(date(d)))), 'Missing creation date');
    items.sort((a,b)=>Date.parse(date(a))-Date.parse(date(b)) || a.name.localeCompare(b.name));
    for(const d of items) unique(ids,leaf(d),code(prefix,ids.size+1));
    return ids;
  }
  const customers=assign('customers','createdAt','CUST');
  const orders=assign('orders','createdAt','ORD');
  const bottles=assign('bottleRecords','borrowedAt','BTL');
  const result=docs.map(d=>{
    const f=structuredClone(d.fields), p=from(d).split('/');
    const uid=p[1],id=leaf(d);
    if(p[0]==='customers' && p[2]==='orders') {
      check(original.has(p.slice(0,4).join('/')),'Orphan receipt');
      p[3]=orders.get(p[3]);
      f.orderNumber=str(p[3]);
    }
    switch(type(d)){
      case 'customers':
      case 'orders':
        check(customers.has(uid),'Unknown customer');
        f.customerCode=str(customers.get(uid));
        break;
      case 'bottleRecords': {
        const oldOrder=field(d,'orderId');
        check(original.has('customers/'+uid+'/orders/'+oldOrder),'Orphan bottle');
        check(!f.previousBottleId,'Bottle already migrated');
        p[3]=bottles.get(id);
        f.previousBottleId=str(id);
        f.bottleCode=str(p[3]);
        f.sequence=int(Number(p[3].slice(4)));
        f.orderNumber=f.orderId=str(orders.get(oldOrder));
        f.customerCode=str(customers.get(uid));
        break;
      }
      case 'notificationReads':
        for(const value of Object.values(f)){
          for(const item of value.arrayValue?.values || []){
            const parts=item.stringValue.split('/');
            const admin=p[3]==='admin', pos=admin?1:0;
            const group=admin?parts[0]:'orders';
            const map=group==='orders'?orders:group==='returns'?bottles:null;
            if(map?.has(parts[pos]))parts[pos]=map.get(parts[pos]);
            item.stringValue=parts.join('/');
          }
        }
        break;
      case 'auditLogs': {
        const area=field(d,'area'),target=field(d,'targetId');
        if(area==='customers' && customers.has(target)){
          f.subject=str('Customer '+customers.get(target));
        }else if((area==='orders'||area==='refunds')&&orders.has(target)){
          f.targetId=f.subject=str(orders.get(target));
        }else if(area==='bottles'&&bottles.has(target)){
          f.targetId=str(bottles.get(target));
          const bottle=docs.find(b=>type(b)==='bottleRecords'&&leaf(b)===target);
          f.subject=str((field(bottle,'productName')||'Bottle')+' · '+orders.get(field(bottle,'orderId')));
        }
        break;
      }
    }
    const dest=p.join('/');
    check(p.every(Boolean) && (dest===from(d)||!original.has(dest)),'Destination conflict');
    return projectDoc(dest,f);
  });
  result.push(projectDoc('sequences/customers',{last:int(customers.size)}),
    projectDoc('sequences/checkout',{orders:int(orders.size),bottles:int(bottles.size)}));
  const next=byPath(result);
  check(next.size===docs.length+2,'ID collision');
  for(const d of result){
    const p=from(d).split('/');
    if(type(d)==='bottleRecords'||type(d)==='paymentProofs'){
      const parent=next.get('customers/'+p[1]+'/orders/'+field(d,'orderNumber'));
      check(parent && field(parent,'customerCode')===customers.get(p[1]), 'Broken order link');
    }
  }
  console.log('Numbered',customers.size,'customers,',orders.size,'orders,',bottles.size,'bottles.');
  return result;
}
if(require.main===module) main(sequential,2).catch(e=>{
  console.error(e.message.slice(0,170));process.exitCode=1;
});
