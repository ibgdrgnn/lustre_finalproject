const assert=require('node:assert/strict');
const fs=require('node:fs');
const firebase='demo-refillronda';
const host=process.env.FIRESTORE_EMULATOR_HOST;
assert.match(host||'',/^(localhost|127\.0\.0\.1):\d+$/);
const db='projects/'+firebase+'/databases/(default)';
const base='http://'+host+'/v1/'+db+'/documents';
const admin=fs.readFileSync('firestore.rules','utf8').match(/request\.auth\.uid == '([^']+)'/)[1];
// Local Firestore emulator mock users. All requests are restricted to loopback.
function mockUser(uid){
  const parts=[{alg:'none',typ:'JWT'}, {sub:uid,user_id:uid,email:'tester@example.test',email_verified:false,aud:firebase,iss:'https://securetoken.google.com/'+firebase,iat:0,exp:4102444800,firebase:{sign_in_provider:'custom',identities:{}}}];
  return parts.map(x=>Buffer.from(JSON.stringify(x)).toString('base64url')).join('.')+'.';
}
async function check(uid,path,expected,body,method){
  const r=await fetch(base+path,{method:method||(body?'POST':'GET'),headers:{'Content-Type':'application/json',Authorization:'Bearer '+mockUser(uid)},body:body&&JSON.stringify(body)});
  const value=await r.json();
  assert.equal(r.status,expected,JSON.stringify(value).slice(0,710));
  return value;
}
const order='/customers/CUST-0003/orders/order123';
const log='/auditLogs/check';
const write=(path,data)=>({update:{name:db+'/documents'+path,fields:Object.fromEntries(Object.entries(data).map(([k,v])=>[k,{stringValue:v}]))}});
const change=write(log,{actorId:admin,actorEmail:'tester@example.test',area:'orders',action:'Order status changed',subject:'RR-ORDER12',targetId:'order123',detail:'Placed → Confirmed'});
change.updateTransforms=[{fieldPath:'createdAt',setToServerValue:'REQUEST_TIME'}];
(async()=>{
  const put=(path,data)=>({update:{name:db+'/documents'+path,fields:Object.fromEntries(Object.entries(data).map(([k,v])=>[k, typeof v==='number'?{integerValue:String(v)}:{stringValue:v}]))}});
  const counters='/idCounters/checkout', accounts='/idCounters/customers';
  const guard='/idCounters/registrationGuard';
  const digest=u=>'u'+require('node:crypto').createHash('sha256').update(u).digest('hex');
  const flag=(u)=>{
    const w=put(guard,{});
    const k=digest(u);
    w.update.fields[k]={booleanValue:true};
    w.updateMask={fieldPaths:[k]};
    return w;
  };
  const init=await fetch(base+':commit',{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer owner'},body:JSON.stringify({writes:[flag('previously-disabled'),put(accounts,{last:0}),put(counters,{orders:12,bottles:6})]})});
  assert.equal(init.status,200);
  const create=(u,n)=>{
    const customerCode='CUST-000'+n;
    const p=put('/customers/'+customerCode,{displayName:'Customer', customerCode,authUid:u});
    p.update.fields.isActive={booleanValue:true};
    p.updateTransforms=[{fieldPath:'createdAt',setToServerValue:'REQUEST_TIME'}];
    return [put(accounts,{last:n}),flag(u),p];
  };
  const findProfiles=(u,target,status=200)=>check(u,':runQuery',status,{structuredQuery:{
    from:[{collectionId:'customers'}],where:{compositeFilter:{op:'AND',filters:[
      {fieldFilter:{field:{fieldPath:'authUid'},op:'EQUAL',value:{stringValue:target}}},
      {fieldFilter:{field:{fieldPath:'isActive'},op:'EQUAL',value:{booleanValue:true}}}
    ]}},limit:2
  }});
  const commit=(u,writes,status=200)=>check(u,':commit',status,{writes});
  await check('a',accounts,200);
  await check('a','/sequences/customers',403);
  await commit(admin,[put('/sequences/admin',{logs:0,products:0})],403);
  await check('a',guard,403);
  await commit('previously-disabled',create('previously-disabled',1),403);
  await commit('a',[flag('a')],403);
  const spoof=create('b',1); spoof[1]=flag('a');
  await commit('b',spoof,403);
  const noProfile=await findProfiles('a','a');
  assert.ok(!noProfile.some(row=>row.document));
  await commit('a',create('a',1));
  const found=await findProfiles('a','a');
  assert.equal(found[0].document.fields.customerCode.stringValue,'CUST-0001');
  await findProfiles('b','a',403);
  await check('a','/customers',403);
  await commit('a',[{...put('/customers/CUST-0001',{authUid:'b'}),updateMask:{fieldPaths:['authUid']}}],403);
  console.log('PASS: first ID, private lookup, ownership and duplicate checks');
  await commit('b',create('b',1),403);
  await commit('b',create('b',2));
  await commit('a',create('a',3),403);
  await commit('a',[put('/customers/CUST-0001',{customerCode:'CUST-0002'})],403);
  await commit('a',[put(accounts,{last:3})],403);
  await commit('a',[put(counters,{orders:13,bottles:6})],403);
  await check('a','/customers/CUST-0002',403);
  const num=(prefix,n)=>prefix+'-'+String(n).padStart(4,'0');
  function checkout(u,ord,start,qty){
    const path='/customers/'+(u==='a'?'CUST-0001':'CUST-0002'), orderId=num('ORD',ord), customerCode=u==='a'?'CUST-0001':'CUST-0002';
    const writes=[put(counters,{orders:ord,bottles:start+qty,customerCode}),
      put(path+'/orders/'+orderId,{status:'Placed',orderNumber:orderId,customerCode,containerDeposit:qty*50,paymentMethod:'GCash'}),
      {...put(path,{ordersPlaced:1}),updateMask:{fieldPaths:['ordersPlaced']}},
      put(path+'/orders/'+orderId+'/paymentProofs/gcash',{orderNumber:orderId})];
    for(let i=1;i<=qty;i++){
      const id=num('BTL',start+i);
      writes.push(put(path+'/bottleRecords/'+id,{sequence:start+i,bottleCode:id,orderId,status:'Borrowed'}));
    }
    return writes;
  }
  await commit('a',checkout('a',13,6,2));
  await commit('b',checkout('b',13,6,2),403);
  await commit('b',checkout('b',14,8,0));
  await commit('a',checkout('a',15,8,12));
  await commit('b',[put('/customers/CUST-0002/bottleRecords/BTL-0009',{orderId:'ORD-0015',bottleCode:'BTL-0009',sequence:9})],403);
  const ret=put('/customers/CUST-0001/bottleRecords/BTL-0007',{status:'Return requested'});
  ret.updateMask={fieldPaths:['status']};
  await commit('a',[ret]);
  await check('a','/customers/CUST-0002/orders/ORD-0014',403);
  console.log("PASS: sequenced accounts, concurrent stale number rejected, GCash, zero/2/12 bottles, returns, isolated customer data.");
  const uid='test-customer',profile='/customers/CUST-0003';
  await check(uid,'/customerLinks/'+uid,403);
  await commit(uid,create(uid,3));
  await check(uid,'/customerLinks/'+uid,403);
  await check('b','/customerLinks/'+uid,403);
  await commit(uid,[put('/customerLinks/'+uid,{customerCode:'CUST-0001'})],403);
  await commit('c',[put('/customerLinks/c',{customerCode:'CUST-0001'})],403);
  await commit('c',[put('/customers/c',{displayName:'Bad'})],403);
  await commit(admin,[put('/adminAccounts/ADMIN-0001/notificationReads/admin',{flag:'read'})]);
  await check(uid,'/adminAccounts/ADMIN-0001/notificationReads/admin',403);
  const save=(actor,path,fields,expected)=>check(actor,':commit',expected,{writes:[{...write(path,fields),updateMask:{fieldPaths:Object.keys(fields)}}]});
  await save(uid,profile,{customerCode:'CUST-0003',displayName:'Test'},200);
  await save(uid,profile,{customerCode:'CUST-0003',displayName:'Updated'},200);
  await save(uid,order,{status:'Placed'},200);
  await save(uid,profile+'/notificationReads/customer',{test:'visible'},200);
  const access=async(flag)=>{
    const patch=write(profile,{customerCode:'CUST-0003',displayName:'Test'});
    patch.updateMask={fieldPaths:['isActive']};
    patch.update.fields.isActive={booleanValue:flag};
    await check(admin,':commit',200,{writes:[patch]});
  };
  await check(admin,'/adminAccounts/ADMIN-0001/notificationReads/admin',200);
  await check(uid,'/adminAccounts/ADMIN-0001',403);
  await commit(uid,[put('/adminAccounts/ADMIN-0001/notificationReads/admin',{flag:'bad'})],403);
  await commit(admin,[put('/adminAccounts/'+admin+'/notificationReads/admin',{flag:'old'})],403);
  await commit(admin,[put('/adminAccounts/ADMIN-0001',{adminCode:'changed'})],403);
  console.log('PASS: only the original admin may read and update numbered notification state');
  await access(false);
  assert.ok(!(await findProfiles(uid,uid)).some(row=>row.document));
  await commit(uid,create(uid,4),403);
  await check(uid,profile,403);
  await check(uid,order,403);
  await check(uid,profile+'/notificationReads/customer',403);
  await save(uid,profile,{customerCode:'CUST-0003',displayName:'Override'},403);
  await save(uid,profile+'/orders/order2',{status:'Placed'},403);
  await save(uid,profile+'/bottleRecords/test',{status:'Borrowed'},403);
  const bypass=write(profile,{customerCode:'CUST-0003',displayName:'Test'});
  bypass.update.fields.isActive={booleanValue:true};
  await check(uid,':commit',403,{writes:[bypass]});
  await check(admin,profile,200);
  await access(true);
  await check(uid,profile,200);
  await check(uid,order,200);
  await check(uid,profile+'/notificationReads/customer',200);
  console.log('PASS: registration, owner access, disable, profile/order and subcollection enforcement, admin re-enable');
  const counter='/idCounters/admin';
  const seed=await fetch(base+':commit',{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer owner'},body:JSON.stringify({writes:[put(counter,{products:39,logs:10})]})});
  assert.equal(seed.status,200);
  await check(uid,counter,403);
  await check(admin,counter,200);
  const step=(n,products=39)=>put(counter,{logs:n,products});
  const event=(number,area='orders',targetId='ORD-0013')=>{
    const e=structuredClone(change);
    e.update.name=db+'/documents/auditLogs/'+num('LOG',number);
    e.update.fields.area.stringValue=area;
    e.update.fields.targetId.stringValue=targetId;
    return e;
  };
  await commit(uid,[step(11)],403);
  await commit(admin,[step(11)],403);
  await commit(admin,[event(11)],403);
  await commit(admin,[step(11),event(12)],403);
  await commit(admin,[write(order,{status:'Confirmed'}),step(11),event(11)]);
  const record=await check(admin,'/auditLogs/LOG-0011',200);
  assert.ok(record.fields.createdAt.timestampValue);
  await check(uid,'/auditLogs/LOG-0011',403);
  await check(uid,'/auditLogs',403);
  await check(admin,'/auditLogs',200);
  await check(admin,'/auditLogs/LOG-0011',403,null,'DELETE');
  await commit(admin,[write(order,{status:'Delivered'}),step(11),event(11)],403);
  assert.equal((await check(admin,order,200)).fields.status.stringValue,'Confirmed');
  const add=[step(12,40),put('/products/PROD-0040',{name:'Soap',sequence:40}),event(12,'products','PROD-0040')];
  await commit(uid,add,403);
  await commit(admin,add);
  await commit(admin,add,403);
  await commit(admin,[put('/products/PROD-0041',{name:'Soap',sequence:41})],403);
  const archive=put('/products/PROD-0040',{name:'Soap',sequence:40});
  archive.update.fields.isActive={booleanValue:false};
  await commit(admin,[archive,step(13,40),event(13,'products','PROD-0040')]);
  assert.equal((await check(uid,'/products/PROD-0040',200)).fields.isActive.booleanValue,false);
  await commit(admin,[put('/products/PROD-0040',{name:'Soap',sequence:41}),step(14,40),event(14,'products','PROD-0040')],403);
  assert.equal((await check(admin,counter,200)).fields.logs.integerValue,'13');
  console.log('PASS: numbered logs, products, archived variant, no duplicate numbers, customer restrictions and failed-change rollback.');
})().catch(e=>{console.error(e);process.exitCode=1})