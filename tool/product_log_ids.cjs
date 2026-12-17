// One-time migration from the ten family records + seven variant overrides.
// Never reissue codes from this script after the catalog is numbered.
'use strict';
const {check,field,str,from,projectDoc,byPath,type,leaf,unique,groups,main} = require('./firestore_layout.cjs');
groups.push('sequences');
const int = n => ({integerValue:String(n)});
const code = (prefix,n) => prefix+'-'+String(n).padStart(4,'0');
const slug = value => value.toLowerCase().replace(/[^a-z0-9]+/g,'-');
const families = ['dish','laundry','soap','conditioner','shampoo','body-wash',
  'hand-sanitizer','dish-soap','fabric-spray','degreaser'];

function convert(docs){
  const old=byPath(docs);
  check(!old.has('sequences/admin'), 'Admin counters already exist');
  const products=docs.filter(d=>type(d)==='products');
  const logs=docs.filter(d=>type(d)==='auditLogs');
  check(products.length===17 && logs.length>0,'Unexpected starting inventory');
  const mapping=new Map(), output=[], seen=new Set();
  for (const family of families) {
    const source=old.get('products/'+family);
    check(source && source.fields.isActive.booleanValue===true,'Check family status');
    seen.add(family);
    for(const v of source.fields.varieties.arrayValue.values) {
      const scent=v.stringValue;
      const key=family+'-'+slug(scent);
      const override=old.get('products/'+key);
      if(override) {
        check(field(override,'scent')===scent,'Unexpected scent override');
        seen.add(key);
      }
      const n=mapping.size+1;
      const id=code('PROD',n);
      unique(mapping,key,id);
      const name=field(source,'name');
      const data={...source.fields,
        name:str(name.toLowerCase().includes(scent.toLowerCase())?name:name+' - '+scent),
        scent:str(scent),...override?.fields, catalogKey:str(key), sequence:int(n)};
      delete data.varieties;
      output.push(projectDoc('products/'+id,data));
    }
  }
  check(seen.size===products.length && mapping.size===39,'Unmapped variant or family');
  const resolve=(id,scent)=>{
    if(mapping.has(id))return mapping.get(id);
    const choice=id==='dish' && scent?.toLowerCase()==='fresh lemon'?'Lemon':scent;
    const match=choice && mapping.get(id+'-'+slug(choice));
    check(match,'Ambiguous old item; review manually');
    return match;
  };
  const time=d=>Date.parse(d.fields.createdAt.timestampValue);
  check(logs.every(d=>Number.isFinite(time(d))), 'Missing audit date');
  logs.sort((a,b)=>time(a)-time(b)||a.name.localeCompare(b.name));
  logs.forEach((doc,i)=>{
    const f=structuredClone(doc.fields);
    if(field(doc,'area')==='products' && field(doc,'targetId')!=='default-products')
      f.targetId=str(resolve(field(doc,'targetId')));
    output.push(projectDoc('auditLogs/'+code('LOG',i+1),f));
  });
  for (const d of docs) {
    const kind=type(d);
    if(kind==='products'||kind==='auditLogs')continue;
    const f=structuredClone(d.fields);
    if(kind==='customers'){
      for(const v of f.favorites?.arrayValue?.values||[])v.stringValue=resolve(v.stringValue);
    }else if(kind==='orders'){
      for(const v of f.items.arrayValue.values){
        const line=v.mapValue.fields;
        line.productId=str(resolve(line.productId.stringValue,line.scent?.stringValue));
      }
    }else if(kind==='bottleRecords'){
      const uid=from(d).split('/')[1];
      const order=old.get('customers/'+uid+'/orders/'+field(d,'orderId'));
      const links=new Set(order.fields.items.arrayValue.values.map(v=>v.mapValue.fields)
        .filter(line=>line.productId.stringValue===field(d,'productId') && line.size.stringValue===field(d,'size'))
        .map(line=>resolve(line.productId.stringValue,line.scent?.stringValue)));
      check(links.size===1,'Ambiguous order-to-bottle link');
      f.productId=str([...links][0]);
    }else if(kind==='notificationReads'){
      for(const v of f.stock?.arrayValue?.values||[]){
        const parts=v.stringValue.split('/');
        check(parts[0]==='stock','Unexpected notification format');
        parts[1]=resolve(parts[1]);
        v.stringValue=parts.join('/');
      }
    }
    output.push(projectDoc(from(d),f));
  }
  output.push(projectDoc('sequences/admin',{products:int(mapping.size),logs:int(logs.length)}));
  check(byPath(output).size===docs.length+23,'Collision in destination paths');
  console.log('Indexed',mapping.size,'varieties including',output.filter(d=>type(d)==='products' && d.fields.isActive.booleanValue===false).length,'archived and',logs.length,'audit records');
  return output;
}
if(require.main===module)main(convert,23).catch(e=>{console.error(e.message.slice(0,160));process.exitCode=1});
