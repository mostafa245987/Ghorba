import assert from 'node:assert/strict'
import {seedLiving} from './livingFixtures.js'

export async function livingTests(t,pool,base,request,call,{user,admin}){
  await seedLiving(pool)
  const peer=(await call('verify',await request({phone:'01000000025'}))).accessToken
  async function api(path,body,token=user,status=200,method=body?'PUT':'GET',key){
    const headers={Authorization:'Bearer '+token,'Content-Type':'application/json'}
    if(key)headers['Idempotency-Key']=key
    const r=await fetch(base+'/api/v1/living/'+path,{method,body:JSON.stringify(body),headers})
    const data=await r.json()
    assert.equal(r.status,status,method+' '+path+' '+JSON.stringify(data.error))
    return data
  }
  const post=(path,b,key,status=200,token=user)=>api(path,b,token,status,'POST',key)
  const twice=async fn=>{
    const [a,b]=await Promise.all([fn(),fn()])
    assert.deepEqual(a,b)
    return a
  }
  const area={governorateId:'1',neighborhoodId:'1'}
  const home={...area,title:'إستُوديو تجريبي',address:'Private road',description:'PrivateMemo',rent:'1200.25',
    propertyType:'studio',furnishing:'partial',availableFrom:'2025-01-01',availableUntil:'2099-12-31'}
  const mine=async()=> (await api('housing/mine')).items[0]
  const browse=async(q='',token=peer)=>(await api('housing?governorateId=1'+q,undefined,token)).items
  let path
  const set=async status=>api(path+'/status',{status,version:(await mine()).version})
  await t.test('living requires a signed-in resident and rejects injected owner/invalid fields',async()=>{
    await api('options',undefined,null,401)
    await api('options',undefined,admin,403)
    await api('roommates/me',{},admin,403)
    for(const extra of [{ownerId:'1'},{status:'published'},{neighborhoodId:'2'},{rent:'0'},{availableFrom:'2026-02-29'},{title:'01000000000'}])
      await post('housing',{...home,...extra},'bad',400)
    assert.equal((await api('options')).tags.length,3)
  })
  await t.test('concurrent draft creation, owner edit, stale edit and private fields',async()=>{
    const {id}=await twice(()=>post('housing',home,'home'))
    path='housing/'+id
    assert.equal((await api('housing/mine')).items.length,1)
    await post('housing',{...home,rent:'123'},'home',409)
    await api(path,undefined,peer,404)
    const {version,address}=await mine()
    assert.equal(address,home.address)
    await api(path,{...home,version},peer,404)
    await api(path,{...home,version,rent:'1201'})
    await api(path,{...home,version},user,409)
    await api(path+'/status',{status:'published',version},user,409)
    await set('published')
    const item=await api(path,undefined,peer)
    assert.equal(item.rent,'1201.00')
    assert.deepEqual(Object.keys(item).sort(),['id','title','rent','propertyType','furnishing','availableFrom',
      'availableUntil','governorateId','neighborhoodId','neighborhood','governorate','saved','distanceKm'].sort())
    assert.deepEqual(await browse('&q=PrivateMemo'),[])
    assert.equal((await browse('&q=استـوديو&maxRent=1201&furnishing=partial&propertyType=studio&on=2030-01-01')).length,1)
    for(const q of ['&minRent=1300','&neighborhoodId=1&on=2024-01-01','&propertyType=house','&offset=20'])assert.deepEqual(await browse(q),[])
    assert.equal((await browse('&lat=30&lon=31&radiusKm=1&sort=distance'))[0].distanceKm,0)
    for(const q of ['&lat=95&lon=31&radiusKm=1','&radiusKm=101','&offset=5001','&minRent=300&maxRent=1'])await api('housing?governorateId=1'+q,undefined,user,400)
  })
  await t.test('private concurrent saves, owner hide, expiry, suspension, rent and archive',async()=>{
    await twice(()=>api(path+'/saved',{saved:true},peer))
    assert.equal((await browse('&saved=1'))[0].saved,true)
    assert.deepEqual(await browse('&saved=1',user),[])
    await api(path+'/status',{version:(await mine()).version,status:'hidden'},user,400)
    await set('draft')
    assert.deepEqual(await browse('&saved=1'),[])
    await set('published')
    const change=s=>pool.execute("UPDATE users SET status=? WHERE phone_number='+201000000023'",[s])
    await change('disabled')
    await api(path,undefined,peer,404)
    await change('active')
    await api(path,{...home,version:(await mine()).version,availableFrom:'2001-01-01',availableUntil:'2002-01-01'})
    assert.deepEqual(await browse(),[])
    await api(path,{...home,version:(await mine()).version})
    await set('rented')
    await api(path,undefined,peer,404)
    await set('archived')
    await api(path,{...home,version:(await mine()).version},user,409)
    assert.equal((await mine()).status,'archived')
  })
  await t.test('same-rent pages use an ID tie break and only public neighborhood distance',async()=>{
    await pool.query(`INSERT INTO housing_listings(owner_id,governorate_id,neighborhood_id,title_ar,description_ar,
      rent_price,furnishing,property_type,address_ar,location,available_from,status)
      WITH RECURSIVE seq AS (SELECT 1 i UNION ALL SELECT i+1 FROM seq WHERE i<21)
      SELECT u.user_id,1,1,'تجريبي','Private note',900,'partial','studio','Private address',
        ST_GeomFromText('POINT(30.5 31.5)',4326),UTC_DATE(),'published'
      FROM users u CROSS JOIN seq WHERE phone_number='+201000000023'`)
    const first=await api('housing?governorateId=1&sort=rent')
    assert.equal(first.next,20)
    const second=await browse('&sort=rent&offset=20')
    assert.equal(second.length,1)
    const ids=[...first.items,...second].map(x=>Number(x.id))
    assert.equal(new Set(ids).size,21)
    assert.deepEqual(ids,[...ids].sort((a,b)=>b-a))
    const near=await browse('&sort=distance&lat=30&lon=31&radiusKm=1')
    assert.equal(near.length,20)
    assert(near.every(x=>Number(x.distanceKm)===0))
  })
  const profile={...area,version:null,visibility:'visible',minimum:'100',maximum:'900',quiet:3,quietMin:2,quietMax:4,
    moveIn:'2030-01-01',self:['2'],preferred:['1']}
  const own=async()=> (await api('roommates/me')).item
  const put=async(extra={},status=200)=>api('roommates/me',{...profile,version:(await own())?.version??null,...extra},user,status)
  const matches=async(token=user)=>(await api('roommates',undefined,token)).items
  await t.test('reciprocal traits, quiet, budget, visibility, self and disabled exclusions',async()=>{
    for(const bad of [{minimum:'901'},{quiet:6},{quietMax:1},{moveIn:'2025-02-30'},{self:['1','1']},{visibility:'public'}])await put(bad,400)
    await put()
    const [item]=await matches()
    assert.deepEqual(Object.keys(item).sort(),['maximum','minimum','moveIn','neighborhood','quiet','traits'])
    assert.equal(item.minimum,'500.00')
    assert.equal((await matches(peer)).length,1)
    for(const v of [{self:[]},{preferred:['3']},{quiet:1},{quietMin:4},{maximum:'499'},{visibility:'private'},{visibility:'paused'}]){
      await put(v)
      assert.deepEqual(await matches(),[])
      assert.deepEqual(await matches(peer),[])
    }
    await put()
    await pool.query("UPDATE users SET status='disabled' WHERE phone_number='+201000000025'")
    assert.deepEqual(await matches(),[])
    await pool.query("UPDATE users SET status='active' WHERE phone_number='+201000000025'")
    const old=await own()
    await put({self:['1','2']})
    await put({version:old.version},409)
    const before=await own()
    await put({preferred:['999'],visibility:'private'},400)
    assert.deepEqual(await own(),before)
  })
  const b={amount:'0.10',categoryId:'1',expenseDate:'2025-12-31',notes:'private'}
  const get=(month='2025-12',token=user)=>api('expenses?month='+month,undefined,token)
  await t.test('expense create idempotency, exact monthly and category sums across years',async()=>{
    for(const bad of [{amount:'0.001'},{amount:'0'},{categoryId:'999'},{expenseDate:'2025-02-29'},{userId:'1'}])
      await post('expenses',{...b,...bad},'bad',400)
    await twice(()=>post('expenses',b,'one'))
    await post('expenses',{...b,amount:'2'},'one',409)
    await post('expenses',{...b,amount:'0.20'},'two')
    await post('expenses',{...b,categoryId:'2',amount:'10.99'},'three')
    await post('expenses',{...b,expenseDate:'2026-01-01'},'four')
    await post('expenses',{...b,expenseDate:'2024-12-31'},'five')
    const data=await get()
    assert.equal(data.total,'11.29')
    assert.deepEqual(data.categories.map(x=>x.total),['0.30','10.99'])
    assert.equal((await get('2026-01')).total,'0.10')
    assert.equal((await get('2024-12')).total,'0.10')
    assert.equal((await get('2025-12',peer)).total,'0.00')
  })
  await t.test('owner-only expense update and delete enforce version and recompute totals',async()=>{
    const {id,version}=(await get()).items[0],path='expenses/'+id
    await api(path,{...b,version},peer,404)
    await api(path,{version},peer,404,'DELETE')
    await api(path,{...b,version})
    await api(path,{...b,version},user,409)
    await api(path,{version},user,409,'DELETE')
    assert.equal((await get()).total,'0.40')
    await api(path,{version:(await get()).items[0].version},user,200,'DELETE')
    assert.equal((await get()).total,'0.30')
    await post('expenses',{...b,categoryId:'2',amount:'10.99'},'three')
    assert.equal((await get()).total,'0.30')
  })
  return peer
}
