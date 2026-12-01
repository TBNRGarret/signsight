const test=require('node:test'),assert=require('node:assert/strict');
const routing=require('../frontend/routing.js');
const sign=(id,latitude,longitude)=>({id,latitude,longitude,qcvn_code:'P.102',name_vi:id,status:'active'});
const near=sign('near',10.777,106.701),along=sign('along',10.8,106.71),far=sign('far',11,107);

test('active route keeps only corridor signs and deduplicates IDs',()=>{
 assert.equal(typeof routing.visibleSigns,'function');
 const rows=routing.visibleSigns({nearby:[near,far],route:[along,along],center:[10.7769,106.7009],radius:500});
 assert.deepEqual(rows.map(r=>r.id),['along']);
});
test('route clearing cannot leave far route-only markers behind',()=>{
 assert.equal(typeof routing.visibleSigns,'function');
 const scope={nearby:[near,far],route:[along],center:[10.7769,106.7009],radius:500};
 assert.deepEqual(routing.visibleSigns(scope).map(s=>s.id),['along']);
 assert.deepEqual(routing.visibleSigns({...scope,route:[]}),[]);
 assert.deepEqual(routing.visibleSigns({...scope,route:null}).map(s=>s.id),['near']);
});
test('the nearby radius does not affect signs on an active route',()=>{
 assert.equal(typeof routing.visibleSigns,'function');
 const middle=sign('middle',10.779,106.7009);
 const scope={nearby:[middle],route:[along],center:[10.7769,106.7009],radius:500};
 assert.equal(routing.visibleSigns(scope).length,1);
 assert.deepEqual(routing.visibleSigns({...scope,radius:100}).map(s=>s.id),['along']);
});
test('the map shows every sign returned for the current view, including ones far from the selected pin',()=>{
 assert.equal(typeof routing.markersInView,'function');
 const rows=routing.markersInView({viewport:[near,far],classId:'',status:''});
 assert.deepEqual(rows.map(row=>row.id),['near','far']);
 assert.deepEqual(routing.markersInView({viewport:[near,far],classId:'',status:'removed'}),[]);
});

test('invalid positions do not bypass nearby scope and longitude wrap works',()=>{
 assert.equal(typeof routing.visibleSigns,'function');
 const wrapped=sign('wrap',0,-179.999);
 const rows=routing.visibleSigns({nearby:[wrapped,sign('bad',NaN,0)],center:[0,179.999],radius:300});
 assert.deepEqual(rows.map(s=>s.id),['wrap']);
});
