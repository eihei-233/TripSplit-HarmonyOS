// Run with Node.js, no package installation required.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {stripTypeScriptTypes}=require('node:module');
const model=fs.readFileSync(path.join(__dirname,'../entry/src/main/ets/model/Ledger.ets'),'utf8');
const compiled=stripTypeScriptTypes(model.replace(/^export /gm,''));
const {sample,cents,shares,calculate,validLedger,validateBook}=new Function(compiled+';return {sample,cents,shares,calculate,validLedger,validateBook}')();
const state=sample();
assert.ok(validLedger(JSON.parse(JSON.stringify(state))));
assert.ok(!validLedger({active:0,books:[]}));
assert.ok(validateBook(state,'新账本',['安','安'],false));
assert.ok(validateBook(state,'新账本',['甲','乙'],true));
assert.equal(validateBook(state,'新账本',['甲','乙'],false),'');
for(const text of ['-1','0','0.000','1.001','1000000','3e4','NaN','']) assert.equal(cents(text),0);
assert.equal(cents('10.05'),1005);
assert.equal(cents('999999.99'),99999999);
assert.equal(shares(1000,[2,0,1]).map(p=>p.value).join(','),'334,333,333');
const book=sample().books[0];
assert.equal(calculate(book).total,27600);
book.items.push({amount:4800,payer:1,split:[1,2]});
const result=calculate(book);
assert.equal(result.total,32400);
assert.equal(result.rows.map(r=>r.net).join(','),'7600,400,-8000');
assert.equal(result.transfers.map(t=>[t.from,t.to,t.value].join('/')).join(','),'2/0/7600,2/1/400');
let seed=728345;
const rand=n=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return Math.floor(seed/4294967296*n)};
for(let z=0;z<10000;z++){
  const n=2+rand(7),names=Array.from({length:n},(_,i)=>i),items=[];
  for(let j=rand(24);j>=0;j--){
    const split=names.filter(()=>rand(2));
    if(!split.length)split.push(rand(n));
    items.push({split,payer:rand(n),amount:1+rand(99999999)});
  }
  const r=calculate({names,items}),net=r.rows.map(o=>o.net);
  assert.equal(r.total,r.rows.reduce((s,o)=>s+o.owed,0));
  assert.equal(r.total,r.rows.reduce((s,o)=>s+o.paid,0));
  for(const t of r.transfers){
    assert.ok(t.value>0);
    net[t.from]+=t.value;
    net[t.to]-=t.value;
  }
  assert.ok(net.every(v=>v===0));
}
console.log('PASS: amounts, fractions, sample transfers, 10000 randomized ledgers.');
