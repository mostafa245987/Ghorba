import assert from 'node:assert/strict'
import {seedDirectory} from './directoryFixtures.js'

export async function directoryTests(t,pool,base,request,call){
  await seedDirectory(pool)
  async function login(n){
    return (await call('verify',await request({phone:'010000000'+n}))).accessToken
  }
  const owner=await login(21),admin=await login(22),user=await login(23),other=await login(24)
  async function api(token,path,body,status=200){
    const r=await fetch(base+'/api/v1'+(path==='/me'?path:'/directory'+path),{
      headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},
      method:path==='/me'?'PATCH':body?'PUT':'GET',body:JSON.stringify(body)})
    const data=await r.json()
    assert.equal(r.status,status,path+' '+JSON.stringify(data.error))
    return data
  }
  const search=async(q='')=>(await api(user,'?governorateId=1'+q)).items
  const mine=async()=>(await api(owner,'/mine')).item
  const categoryId=(await api(user,'/categories')).items.find(c=>c.kind==='provider_service').id
  const b={categoryId,governorateId:'1',neighborhoodId:'1',lat:30,lon:31,fee:'15.50',
    description:'صيانة تجريبية',availability:'offline',services:[{name:'إصلاح',price:'55'}],version:null}
  let key,decision
  await t.test('directory role, field, locality, category and coordinate boundaries',async()=>{
    await api(user,'/mine',b,403)
    await api(owner,'/moderation',undefined,403)
    await api(null,'/categories',undefined,401)
    for(const extra of [{rating:5},{role:'admin'},{status:'approved'},{userId:'1'},{lat:91},{categoryId:'1'},{neighborhoodId:'2'}])
      await api(owner,'/mine',{...b,...extra},400)
    await api(owner,'/mine',{...b,availability:'available'},403)
    assert.equal(await mine(),null)
  })
  await t.test('owner-only listing, hidden pending and service rollback',async()=>{
    key=(await api(owner,'/mine',b)).id
    assert.equal((await api(other,'/mine')).item,null)
    assert.deepEqual(await search('&kind=provider'),[])
    await api(user,'/items/provider/'+key,undefined,404)
    const p=await mine()
    await api(other,'/mine',{...b,services:[{id:p.services[0].id,name:'X',price:'0'}]},404)
    assert.equal((await api(other,'/mine')).item,null)
    await api(owner,'/mine',b,409)
    decision={status:'approved',reason:'Synthetic review',revision:0,version:p.version}
  })
  const moderate=()=>'/moderation/'+key
  await t.test('no self approval, concurrent revision conflict and immutable audit',async()=>{
    await api(owner,moderate(),decision,403)
    const replies=await Promise.all([1,2].map(async()=> (await fetch(base+'/api/v1/directory'+moderate(),{
      method:'PUT',headers:{Authorization:'Bearer '+admin,'Content-Type':'application/json'},body:JSON.stringify(decision)})).status))
    assert.deepEqual(replies.sort(),[200,409])
    for(const table of ['provider_verification_history','moderation_audit_logs']){
      const [logs]=await pool.execute('SELECT reason FROM '+table+' WHERE provider_id=?',[key])
      assert.deepEqual(logs.map(r=>r.reason),[decision.reason])
      await assert.rejects(pool.execute('DELETE FROM '+table+' WHERE provider_id=?',[key]),{sqlState:'45000'})
    }
  })
  await t.test('normalized indexed search, short terms, rank, filters and deterministic pages',async()=>{
    assert.equal((await search('&q=اصلاح'))[0].id,key)
    assert.equal((await search('&q=فـن'))[0].id,key)
    assert.equal((await search('&q=مقهى'))[0].kind,'place')
    assert.equal((await search('&categoryId='+categoryId)).length,1)
    assert.equal((await search('&availability=available')).length,0)
    const all=await search('&sort=name')
    assert.equal(all.length,3)
    for(const [i,v] of all.entries())assert.deepEqual((await search('&sort=name&limit=1&offset='+i))[0],v)
    for(const bad of ['limit=51','sort=sql','radius=3','lat=30&lon=31&radius=50001','categoryId=999','neighborhoodId=2','q=x&q=y'])
      await api(user,'?governorateId=1&'+bad,undefined,400)
  })
  await t.test('minimum rating excludes unrated places and providers',async()=>{
    const all=await search()
    assert.deepEqual(new Set(all.map(x=>x.kind)),new Set(['provider','place']))
    assert(all.every(x=>Number(x.rating)===0))
    assert.deepEqual(await search('&minRating=4'),[])
    assert.deepEqual(await search('&minRating=0'),all)
    await api(user,'?governorateId=1&minRating=6',undefined,400)
  })
  await t.test('higher relevance wins across pages and centers expose latitude first',async()=>{
    const {items}=await api(user,'/centers')
    const cairo=items.find(x=>x.name==='القاهرة')
    assert.deepEqual([cairo.lat,cairo.lon],[30.06263,31.24967])
    await pool.query("UPDATE places SET address_ar='اختبار' WHERE place_id=1")
    await pool.query("UPDATE places SET address_ar='اختبار اختبار اختبار' WHERE place_id=2")
    // Keep IDF nonzero in a tiny corpus. The third place is outside the nearby radius.
    await pool.query(`INSERT INTO places(category_id,governorate_id,neighborhood_id,location,name_ar,address_ar)
      SELECT category_id,1,1,ST_GeomFromText('POINT(30.4 31)',4326),'عينة تجريبية','بعيد' FROM places WHERE place_id=1`)
    const ranked=await search('&q=إختبار')
    assert.equal(ranked.length,2)
    assert(Number(ranked[0].score)>Number(ranked[1].score))
    assert.equal((await search('&q=اختبار&limit=1'))[0].id,'2')
    assert.equal((await search('&q=اختبار&limit=1&offset=1'))[0].id,'1')
  })
  await t.test('distance uses latitude first and resolves exact marker identity',async()=>{
    const near=await search('&lat=30&lon=31&radius=400&sort=distance')
    assert.deepEqual(near.map(x=>[x.kind,x.lat,x.lon]),[['provider',30,31],['place',30.002,31.001]])
    for(const x of near){
      const detail=await api(user,'/items/'+x.kind+'/'+x.id)
      assert.equal(detail.name,x.name)
      assert(!('phone' in detail||'user_id' in detail||'reason' in detail))
    }
  })
  await t.test('name, bio, availability and active services replace projection atomically',async()=>{
    const original=await mine()
    await api(owner,'/me',{fullName:'أصْلَان تجريبي'})
    assert.equal((await search('&q=اصلان'))[0].id,key)
    await api(owner,'/mine',{...b,version:original.version},409)
    await api(owner,'/mine',{...b,version:(await mine()).version,description:'دهانات',availability:'available',services:[{name:'نجارة',price:'30'}]})
    for(const q of ['نجارة','دهانات'])assert.equal((await search('&availability=available&q='+q))[0].id,key)
    for(const q of ['اصلاح','صيانة'])assert.deepEqual(await search('&q='+q),[])
    await api(admin,moderate(),{...decision,revision:1,status:'rejected'},409)
  })
  await t.test('concurrent saved items and guide state are idempotent and isolated',async()=>{
    const twice=(path,body)=>Promise.all([1,2].map(()=>api(user,path,body)))
    for(const path of ['/saved/provider/'+key,'/saved/place/1'])await twice(path,{saved:true})
    assert.deepEqual((await search('&saved=1')).map(x=>x.saved),[1,1])
    assert.equal((await api(owner,'?governorateId=1&saved=1')).items.length,0)
    await twice('/saved/place/1',{saved:false})
    assert.equal((await search('&saved=1')).length,1)
    await twice('/guide/1',{done:true})
    const guide=await api(user,'/guide?governorateId=1')
    assert.equal(guide.items[0].done,1)
    assert.equal(guide.tips.length,1)
    assert.equal(Number((await api(owner,'/guide?governorateId=1')).items[0].done),0)
    await twice('/guide/1',{done:false})
  })
  await t.test('disabled account, suspended and rejected listings disappear everywhere',async()=>{
    const set=status=>pool.execute("UPDATE users SET status=? WHERE phone_number='+201000000021'",[status])
    await set('disabled')
    assert.deepEqual(await search('&kind=provider'),[])
    await set('active')
    for(const status of ['suspended','rejected']){
      const {version,revision}=await mine()
      await api(admin,moderate(),{status,version,revision,reason:'Test'})
      assert.deepEqual(await search('&saved=1'),[])
      await api(user,'/items/provider/'+key,undefined,404)
      assert.equal((await mine()).availability,'offline')
    }
  })
  return {user,admin}
}
