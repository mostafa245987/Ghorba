import {readFileSync} from 'node:fs'
import {dirname,join} from 'node:path'
import {fileURLToPath} from 'node:url'
import {pageOfTwenty} from './pagination.js'
import {project} from './projection.js'
import express from 'express'
import {rateLimit} from 'express-rate-limit'
import {authenticate,allowRoles,check,one,transaction} from './auth.js'
import {fields,id,text,locality} from './account.js'

const __dirname=dirname(fileURLToPath(import.meta.url))
const aswanMeta=new Map()
try {
  const seed=JSON.parse(readFileSync(join(__dirname,'data','aswan_seed.json'),'utf8'))
  for(const p of seed.places??[]){
    aswanMeta.set(p.name_ar,{
      mapsUrl:p.maps_url??null,
      about:p.about??null,
      website:p.website??null,
      socialLinks:Array.isArray(p.social_links)?p.social_links:[],
      plusCode:p.plus_code??null,
      images:Array.isArray(p.images)?p.images:[],
      imageUrl:p.image_url??null,
      nameEn:p.name_en??null,
      badge:p.badge_text_ar??null,
    })
  }
} catch {}

const rows = async (db,sql,args=[]) => (await db.execute(sql,args))[0]
const found = value => {check(value,404,'not_found'); return value}
const valid = (n,min,max) => {check(Number.isFinite(n)&&n>=min&&n<=max);return n}
function integer(value,max) {
  check(typeof value==='string' && /^\d{1,5}$/.test(value))
  return valid(Number(value),0,max)
}
function price(value){
  check(typeof value==='string' && /^\d{1,8}(\.\d{1,2})?$/.test(value))
  return value
}
function point(lat,lon){
  return `POINT(${valid(lat,-90,90)} ${valid(lon,-179.999999,180)})`
}

const providerFields=`p.provider_id id,u.full_name name,p.bio_ar description,
  p.inspection_fee fee,p.availability_status availability,p.verification_status status`
const services=(db,key,all=false)=>rows(db,`SELECT provider_service_id id,
  service_name_ar name,indicative_price price,is_active active FROM provider_services
  WHERE provider_id=? ${all?'':'AND is_active=1'} ORDER BY provider_service_id`,[key])
const management=`SELECT ${providerFields},p.category_id categoryId,p.governorate_id governorateId,
  p.neighborhood_id neighborhoodId,ROUND(ST_Latitude(p.location),7) lat,ROUND(ST_Longitude(p.location),7) lon,
  p.moderation_revision revision,p.moderation_reason reason,d.source_version version
  FROM service_providers p JOIN users u USING(user_id)
  LEFT JOIN provider_search_documents d USING(provider_id)`

async function listing(db,user,b) {
  fields(b,['version','governorateId','neighborhoodId','categoryId','lat','lon','description','fee','availability','services'])
  const p=await one(db,management+' WHERE p.user_id=? FOR UPDATE',[user])
  check((p?.version??null)===b.version,409,'retry')
  check(['offline','available','busy'].includes(b.availability))
  check(b.availability==='offline'||p?.status==='approved',403,'forbidden')
  await locality(db,b.governorateId,id(b.neighborhoodId))
  check(await one(db,"SELECT 1 FROM service_categories WHERE category_id=? AND category_kind='provider_service' FOR SHARE",[id(b.categoryId)]))
  const set=`category_id=?,governorate_id=?,neighborhood_id=?,location=ST_GeomFromText(?,4326),
    bio_ar=?,inspection_fee=?,availability_status=?`
  const args=[b.categoryId,b.governorateId,b.neighborhoodId,point(b.lat,b.lon),text(b.description,1500),price(b.fee),b.availability,user]
  if(p)await db.execute('UPDATE service_providers SET '+set+' WHERE user_id=?',args)
  else await db.execute('INSERT INTO service_providers SET '+set+',user_id=?',args)
  const key=p?.id??(await one(db,'SELECT provider_id FROM service_providers WHERE user_id=?',[user])).provider_id
  check(Array.isArray(b.services)&&b.services.length<=20)
  const owned=new Set((await services(db,key,true)).map(s=>s.id))
  await db.execute('UPDATE provider_services SET is_active=0 WHERE provider_id=?',[key])
  for(const s of b.services){
    fields(s,['id','name','price'])
    const args=[text(s.name,160),price(s.price),key]
    if(s.id==null)await db.execute('INSERT INTO provider_services(service_name_ar,indicative_price,provider_id) VALUES(?,?,?)',args)
    else {
      found(owned.delete(id(s.id)))
      await db.execute(`UPDATE provider_services SET service_name_ar=?,indicative_price=?,is_active=1
        WHERE provider_id=? AND provider_service_id=?`,[...args,s.id])
    }
  }
  await project(db,user)
  return {id:key}
}

async function decide(db,user,key,b){
  fields(b,['revision','status','reason','version'])
  check(['approved','rejected','suspended'].includes(b.status))
  const p=found(await one(db,`SELECT p.user_id,p.verification_status,p.moderation_revision,d.source_version
    FROM service_providers p JOIN provider_search_documents d USING(provider_id)
    WHERE p.provider_id=? FOR UPDATE`,[id(key)]))
  check(p.user_id!==user,403,'forbidden')
  check(p.moderation_revision===b.revision && p.source_version===b.version && p.verification_status!==b.status,409,'retry')
  // V016 writes both immutable journals and stamps the verifier.
  await db.execute(`UPDATE service_providers SET verification_status=?,availability_status='offline',
    moderation_revision=moderation_revision+1,moderator_id=?,moderation_reason=? WHERE provider_id=?`,
    [b.status,user,text(b.reason,500),key])
  return {revision:b.revision+1}
}

function tokens(q){
  if(!q)return []
  const words=text(q,80).replace(/[أإآ]/g,'ا').replace(/[ـًٌٍَُِّْ]/g,'').match(/[\p{L}\p{N}]+/gu)
  check(words && words.length<=6)
  return words
}
const kinds=['provider','place']
async function discover(db,user,q,detail){
  const {governorateId:g,neighborhoodId:n,categoryId:c,kind,availability,sort='rank'}=q
  check(kind===undefined||kinds.includes(kind))
  check(['rank','rating','distance','name'].includes(sort))
  const near=['lat','lon','radius'].some(k=>q[k]!==undefined)
  check(sort!=='distance'||near)
  if(!detail)await locality(db,id(g),n===undefined?null:id(n))
  if(c!==undefined)check(await one(db,'SELECT 1 FROM service_categories WHERE category_id=?',[id(c)]))
  if(availability!==undefined)check(['available','busy','offline'].includes(availability))
  const limit=valid(integer(q.limit??'20',50),1,50),offset=integer(q.offset??'0',5000)
  const words=tokens(q.q)
  const long=words.filter(w=>w.length>=3).map(w=>'+'+w+'*').join(' ')
  const args=[]
  const bind=v=>{args.push(v);return '?'}
  const parts=kinds.filter(k=>!kind||kind===k).map(k=>{
    const provider=k==='provider', key='p.'+k+'_id'
    const doc=provider?'d.search_ar':'p.search_ar'
    const fav=`EXISTS(SELECT 1 FROM saved_${k}s f WHERE f.user_id=${bind(user)} AND f.${k}_id=${key})`
    const score=long?`MATCH(${doc}) AGAINST(${bind(long)} IN BOOLEAN MODE)`:'0'
    let distance='NULL'
    if(near){
      check([q.lat,q.lon,q.radius].every(s=>typeof s==='string'&&/^-?\d+(\.\d+)?$/.test(s)))
      distance=`ST_Distance_Sphere(p.location,ST_GeomFromText(${bind(point(+q.lat,+q.lon))},4326))`
    }
    const where=['g.is_active=1','n.is_active=1']
    if(provider)where.push("p.verification_status='approved' AND u.status='active' AND u.is_phone_verified=1 AND u.role='provider'")
    if(detail)where.push(key+'='+bind(id(detail)))
    else where.push('p.governorate_id='+bind(g))
    if(n)where.push('p.neighborhood_id='+bind(n))
    if(c)where.push('p.category_id='+bind(c))
    if(availability)where.push(provider?'p.availability_status='+bind(availability):'FALSE')
    if(q.minRating!==undefined)where.push('p.avg_rating>='+bind(integer(q.minRating,5)))
    for(const w of words)if(w.length<3)where.push(`LOCATE(${bind(w)},${doc})>0`)
    if(long)where.push(`MATCH(${doc}) AGAINST(${bind(long)} IN BOOLEAN MODE)`)
    return `SELECT '${k}' kind,${provider?providerFields:
      "p.place_id id,p.name_ar name,p.address_ar description,NULL fee,NULL availability,IF(p.is_verified,'verified','unverified') status"},
      c.name_ar category,n.name_ar neighborhood,p.avg_rating rating,p.reviews_count reviews,
      ROUND(ST_Latitude(p.location),7) lat,ROUND(ST_Longitude(p.location),7) lon,${fav} saved,${score} score,${distance} distance,
      ${provider?'NULL':'p.opening_hours_ar'} hours,
      ${provider?'NULL':'p.image_url'} imageUrl,
      ${provider?'NULL':'p.badge_text_ar'} badge,
      ${provider?'0':'p.is_open_24h'} open24h
      FROM ${provider?'service_providers p JOIN users u USING(user_id) JOIN provider_search_documents d USING(provider_id)':'places p'}
      JOIN service_categories c ON c.category_id=p.category_id JOIN governorates g ON g.governorate_id=p.governorate_id
      JOIN neighborhoods n ON n.neighborhood_id=p.neighborhood_id WHERE ${where.join(' AND ')}`
  })
  const filters=['1']
  if(near)filters.push('distance<='+bind(valid(+q.radius,1,50000)))
  if(q.saved!==undefined){check(q.saved==='1');filters.push('saved=1')}
  const order={rank:'score DESC,rating DESC',distance:'distance',rating:'rating DESC',name:'name'}[sort]
  const items=await rows(db,`SELECT * FROM (${parts.join(' UNION ALL ')}) results WHERE ${filters.join(' AND ')}
    ORDER BY ${order},kind,id LIMIT ${limit+1} OFFSET ${offset}`,args)
  for(const item of items){
    item.saved=Number(item.saved)
    if(item.kind==='place'){
      item.open24h=Number(item.open24h)
      const meta=aswanMeta.get(item.name)
      item.mapsUrl=meta?.mapsUrl??`https://www.google.com/maps/search/?api=1&query=${item.lat},${item.lon}`
      if(meta?.about)item.about=meta.about
      if(meta?.website)item.website=meta.website
      if(meta?.socialLinks?.length)item.socialLinks=meta.socialLinks
      if(meta?.plusCode)item.plusCode=meta.plusCode
      if(meta?.nameEn)item.nameEn=meta.nameEn
      if(meta?.images?.length)item.images=meta.images
      else if(item.imageUrl)item.images=[item.imageUrl]
      else item.images=[]
      if(!item.imageUrl && meta?.imageUrl)item.imageUrl=meta.imageUrl
      if(!item.badge && meta?.badge)item.badge=meta.badge
    }
  }
  if(detail){
    const result=found(items[0])
    if(kind==='provider')result.services=await services(db,result.id)
    return result
  }
  return {items:items.slice(0,limit),next:items.length>limit&&offset+limit<=5000?offset+limit:null}
}

export function registerDirectory(app,pool){
  const api=express.Router()
  app.use('/api/v1/directory',api)
  api.use(rateLimit({windowMs:60000,limit:200,message:{error:{code:'rate_limited'}}}),
    authenticate(pool),express.json({limit:'32kb',inflate:false}))
  function route(method,path,keys,role,fn){
    api[method](path,role?allowRoles(role):(req,res,next)=>next(),async(req,res)=>{
      check(Object.keys(req.query).every(k=>keys.includes(k)&&typeof req.query[k]==='string'))
      const user=req.user.user_id
      const result=await transaction(pool,async db=>{
        if(method!=='get')check(await one(db,`SELECT 1 FROM users WHERE user_id=? AND role=? AND status='active'
          AND is_phone_verified=1 FOR UPDATE`,[user,req.user.role]),401,'invalid_session')
        return fn(db,user,req.query,req.params,req.body)
      })
      res.json(result)
    })
  }
  route('get','/centers',[],null,async db=>({items:await rows(db,
    'SELECT governorate_id id,name_ar name,ROUND(ST_Latitude(center),7) lat,ROUND(ST_Longitude(center),7) lon FROM governorates WHERE is_active=1 ORDER BY name_ar,governorate_id')}))
  route('get','/categories',[],null,async db=>({items:await rows(db,
    'SELECT category_id id,name_ar name,category_kind kind FROM service_categories ORDER BY sort_order,category_id')}))
  route('get','/',['governorateId','neighborhoodId','categoryId','q','sort','kind','availability','minRating','offset','limit','saved','lat','lon','radius'],null,
    (db,user,q)=>discover(db,user,q))
  route('get','/items/:kind/:id',[],null,(db,user,q,p)=>{
    check(kinds.includes(p.kind))
    return discover(db,user,{kind:p.kind},p.id)
  })
  route('put','/saved/:kind/:id',[],null,async(db,user,q,p,b)=>{
    fields(b,['saved'])
    check(kinds.includes(p.kind)&&typeof b.saved==='boolean')
    const table='saved_'+p.kind+'s',key=p.kind+'_id'
    if(b.saved){
      await discover(db,user,{kind:p.kind},p.id)
      await db.execute(`INSERT INTO ${table}(user_id,${key}) VALUES(?,?) ON DUPLICATE KEY UPDATE user_id=user_id`,[user,p.id])
    }else await db.execute(`DELETE FROM ${table} WHERE user_id=? AND ${key}=?`,[user,id(p.id)])
    return b
  })
  route('get','/guide',['governorateId','neighborhoodId'],null,async(db,user,q)=>{
    const g=id(q.governorateId),n=q.neighborhoodId??null
    await locality(db,g,n)
    return {
      items:(await rows(db,`SELECT i.checklist_item_id id,title_ar name,description_ar description,priority,
        COALESCE(is_completed,0) done FROM starter_checklist_items i LEFT JOIN user_checklist_progress x
        ON i.checklist_item_id=x.checklist_item_id AND x.user_id=? WHERE i.governorate_id=?
        ORDER BY sort_order,i.checklist_item_id LIMIT 100`,[user,g])).map(item=>({...item,done:Number(item.done)})),
      tips:await rows(db,`SELECT title_ar name,body_ar description,author_label author FROM local_tips t
        LEFT JOIN neighborhoods n USING(neighborhood_id) WHERE t.governorate_id=?
        AND (t.neighborhood_id IS NULL OR (n.is_active=1 AND (? IS NULL OR t.neighborhood_id=?)))
        ORDER BY updated_at DESC,tip_id LIMIT 50`,[g,n,n]),
      contacts:await rows(db,`SELECT title_ar name,phone_number phone FROM emergency_contacts
        WHERE governorate_id=? ORDER BY sort_order,contact_id LIMIT 50`,[g])
    }
  })
  route('put','/guide/:id',[],null,async(db,user,q,p,b)=>{
    fields(b,['done'])
    check(typeof b.done==='boolean')
    const item=found(await one(db,'SELECT governorate_id FROM starter_checklist_items WHERE checklist_item_id=?',[id(p.id)]))
    await locality(db,item.governorate_id,null)
    await db.execute(`INSERT INTO user_checklist_progress(user_id,checklist_item_id,governorate_id,is_completed,completed_at)
      VALUES(?,?,?,?,IF(?,NOW(6),NULL)) ON DUPLICATE KEY UPDATE
      completed_at=IF(?,COALESCE(completed_at,NOW(6)),NULL),is_completed=?`,[user,p.id,item.governorate_id,b.done,b.done,b.done,b.done])
    return b
  })
  route('get','/mine',[],'provider',async(db,user)=>{
    const item=await one(db,management+' WHERE p.user_id=?',[user])
    if(item)item.services=await services(db,item.id)
    return {item:item??null}
  })
  route('put','/mine',[],'provider',(db,user,q,p,b)=>listing(db,user,b))
  route('get','/moderation',['offset'],'admin',async(db,user,q)=>{
    const offset=integer(q.offset??'0',5000)
    const items=await rows(db,management+` WHERE d.provider_id IS NOT NULL ORDER BY p.provider_id LIMIT 21 OFFSET ${offset}`)
    for(const item of items.slice(0,20))item.services=await services(db,item.id)
    return pageOfTwenty(items,offset)
  })
  route('put','/moderation/:id',[],'admin',(db,user,q,p,b)=>decide(db,user,p.id,b))
}
