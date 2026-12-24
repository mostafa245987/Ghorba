import assert from 'node:assert/strict'

export async function accountTests(t,pool,base,request,call,input) {
  const [catalog]=await pool.query('SELECT governorate_id id,name_ar name,ST_SRID(center) srid,ST_Latitude(center) lat,ST_Longitude(center) lon,is_active active FROM governorates ORDER BY governorate_id')
  const aswan=catalog.find(x=>x.name==='أسوان')
  await t.test('V019 fresh and replay load 27 unique Egyptian capital points',()=>{
    assert.equal(catalog.length,27)
    assert.equal(new Set(catalog.map(x=>x.name)).size,27)
    assert.equal(catalog[0].name,'القاهرة')
    assert(catalog.every(x=>Number(x.active)===1&&Number(x.srid)===4326&&x.lat>22&&x.lat<32&&x.lon>25&&x.lon<35))
    assert(Math.abs(aswan.lat-24.09082)<1e-7&&Math.abs(aswan.lon-32.89942)<1e-7)
  })
  const [inactive]=await pool.query("INSERT INTO governorates(name_ar,center,is_active) VALUES ('Offline',ST_GeomFromText('POINT(30 31)',4326),0)")
  await pool.query(`INSERT INTO neighborhoods(governorate_id,name_ar,center,is_active) VALUES
   (1,'Test',ST_GeomFromText('POINT(30 31)',4326),1),
   (1,'Disabled',ST_GeomFromText('POINT(30 31)',4326),0),
   (2,'Other',ST_GeomFromText('POINT(30 31)',4326),1)`)
  async function login(phone) {
    return call('verify',await request({...input,phone,governorate:phone.endsWith("7")?"أسوان":input.governorate}))
  }
  const a=await login('01000000006'), b=await login('01000000007')
  const addr='/me/addresses'
  const body={label:'Home',streetDetails:'Test Street',governorateId:'1',
    neighborhoodId:'1',latitude:30.1,longitude:31.2,isDefault:true}
  async function api(method,path,status,data,key,token=a.accessToken) {
    const headers={Authorization:'Bearer '+token}
    if(data)headers['Content-Type']='application/json'
    if(key)headers['Idempotency-Key']=key
    const r=await fetch(base+'/api/v1'+path,{method,headers,body:data?JSON.stringify(data):undefined})
    const out=r.status===204?null:await r.json()
    assert.equal(r.status,status,method+' '+path+' '+(out?.error?.code??''))
    return out
  }
  const list=async()=> (await api('GET',addr,200)).items
  await t.test('public active localities and bounded preflight',async()=>{
    const result=await fetch(base+'/api/v1/governorates')
    const items=(await result.json()).items
    assert.equal(items.length,27)
    for(const g of catalog)assert(items.some(x=>x.name===g.name&&x.id===String(g.id)))
    const registered=await api('GET','/me',200,null,null,b.accessToken)
    assert.equal(registered.governorateId,String(aswan.id))
    assert.equal((await api('GET','/governorates/'+aswan.id+'/neighborhoods',200)).items.length,0)
    await api('PATCH','/me',200,{governorateId:'1'},null,b.accessToken)
    assert.equal((await api('GET','/governorates/1/neighborhoods',200)).items.length,1)
    await api('GET','/governorates/'+inactive.insertId+'/neighborhoods',400)
    const r=await fetch(base+'/api/v1/me',{method:'OPTIONS',headers:{Origin:'http://localhost:7357'}})
    assert.equal(r.status,204)
    assert.match(r.headers.get('access-control-allow-methods'),/PATCH/)
    assert.match(r.headers.get('access-control-allow-headers'),/Idempotency-Key/)
  })
  await t.test('invalid credential, field injection, location and size validation',async()=>{
    await api('GET','/me',401,null,null,'bad')
    await api('GET','/me?userId=5',400)
    const unsupported=await fetch(base+'/api/v1/me',{method:'PATCH',body:'text',
      headers:{Authorization:'Bearer '+a.accessToken}})
    assert.equal(unsupported.status,415)
    for(const patch of [{role:'admin'},{phone:'x'},{userId:'1'},{fullName:'   '},
      {email:'invalid'},{governorateId:String(inactive.insertId)},{neighborhoodId:'2'},{neighborhoodId:'3'}])
      await api('PATCH','/me',400,patch)
    await api('PATCH','/me',413,{fullName:'x'.repeat(9000)})
    for(const change of [{latitude:123},{userId:'1'},{neighborhoodId:'3'},{neighborhoodId:'2'}])
      await api('POST',addr,400,{...body,...change},'invalid')
    await api('POST',addr,400,body)
    assert.equal((await list()).length,0)
  })
  await t.test('profile round trip and isolation',async()=>{
    const value=await api('PATCH','/me',200,{fullName:'Updated',neighborhoodId:'1',email:'test@example.invalid'})
    assert.equal(value.neighborhood,'Test')
    assert.match(value.updatedAt,/Z$/)
    assert.ok(Number.isFinite(Date.parse(value.createdAt)))
    assert.equal(value.id,a.user.user_id)
    assert.deepEqual(await api('GET','/me',200),value)
    assert.notEqual((await api('GET','/me',200,null,null,b.accessToken)).fullName,value.fullName)
  })
  let first,second
  await t.test('concurrent exact create and conflicting key',async()=>{
    const pair=await Promise.all([1,2].map(()=>api('POST',addr,201,body,'same')))
    assert.deepEqual(pair[0],pair[1])
    first=pair[0].id
    assert.equal(typeof first,'string')
    assert.equal(pair[0].longitude,31.2)
    await api('POST',addr,409,{...body,label:'Changed'},'same')
    const race=await Promise.all(['One','Two'].map(label=>fetch(base+'/api/v1'+addr,{
      method:'POST',headers:{Authorization:'Bearer '+a.accessToken,'Idempotency-Key':'race','Content-Type':'application/json'},
      body:JSON.stringify({...body,label,isDefault:false})})))
    assert.deepEqual(race.map(r=>r.status).sort(),[201,409])
    second=(await race.find(r=>r.ok).json()).id
    assert.equal((await list()).length,2)
  })
  await t.test('ownership on every address operation',async()=>{
    for(const [verb,suffix,data] of [['PATCH','',{label:'x'}],['DELETE',''],['PUT','/default']])
      await api(verb,addr+'/'+first+suffix,404,data,null,b.accessToken)
    assert.deepEqual((await api('GET',addr,200,null,null,b.accessToken)).items,[])
    assert.equal((await api('PATCH',addr+'/'+first,200,{label:'Edited'})).label,'Edited')
  })
  await t.test('two default changes serialize and injected insert failure rolls back',async()=>{
    await Promise.all([first,second].map(id=>api('PUT',addr+'/'+id+'/default',200)))
    const before=await list()
    assert.equal(before.filter(x=>x.isDefault).length,1)
    await pool.query("CREATE TRIGGER test_failure BEFORE INSERT ON idempotency_requests FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='fixture'")
    try {await api('POST',addr,500,body,'rollback')} finally {await pool.query('DROP TRIGGER test_failure')}
    assert.deepEqual(await list(),before)
  })
  await t.test('delete and booking FK protection',async()=>{
    await api('DELETE',addr+'/'+second,204)
    await pool.query(`INSERT INTO users(user_id,full_name,phone_number,role,governorate_id,is_phone_verified,status)
      VALUES (101,'Provider','+201000000011','provider',1,1,'active'),(102,'Admin','+201000000012','admin',1,1,'active')`)
    await pool.query(`INSERT INTO service_providers(provider_id,user_id,category_id,governorate_id,neighborhood_id,location,bio_ar,inspection_fee)
      SELECT 1,101,category_id,1,1,ST_GeomFromText('POINT(30 31)',4326),'Fixture',20 FROM service_categories WHERE slug='technicians'`)
    await pool.query("UPDATE service_providers SET verification_status='approved',moderator_id=102,moderation_revision=1,moderation_reason='test' WHERE provider_id=1")
    await pool.query("INSERT INTO provider_services(provider_id,service_name_ar,indicative_price) VALUES(1,'Test',20)")
    await pool.execute(`INSERT INTO service_bookings SET booking_code='TEST',user_id=?,provider_id=1,technician_id=101,
      provider_service_id=1,address_id=?,idempotency_key='test',request_hash=REPEAT('x',32),
      address_snapshot=JSON_OBJECT('street','Test'),service_snapshot=JSON_OBJECT('title','Test'),
      inspection_fee_snapshot=20,issue_tags=JSON_ARRAY(),problem_description='test',
      urgency_type='emergency',payment_method='cash',changed_by_user_id=?`,[a.user.user_id,first,a.user.user_id])
    assert.equal((await api('DELETE',addr+'/'+first,409)).error.code,'address_in_use')
    assert.equal((await list()).length,1)
  })
  await t.test('only an expired access token receives refresh signal',async()=>{
    await pool.execute('UPDATE auth_sessions SET created_at=NOW()-INTERVAL 1 HOUR, access_expires_at=NOW()-INTERVAL 1 MINUTE, expires_at=NOW()+INTERVAL 1 DAY WHERE user_id=?',[a.user.user_id])
    const get=()=>fetch(base+'/api/v1/me',{headers:{Authorization:'Bearer '+a.accessToken}})
    assert.equal((await get()).headers.get('x-session-expired'),'1')
    await pool.execute('UPDATE auth_sessions SET revoked_at=NOW() WHERE user_id=?',[a.user.user_id])
    assert.equal((await get()).headers.get('x-session-expired'),null)
  })
}
