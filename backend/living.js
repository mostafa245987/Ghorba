import express from 'express'
import {rateLimit} from 'express-rate-limit'
import {createHash} from 'node:crypto'
import {authenticate,allowRoles,check,one,transaction} from './auth.js'
import {fields,id,text,locality} from './account.js'

const rows=async(db,sql,args=[])=>(await db.execute(sql,args))[0]
const found=x=>{check(x,404,'not_found');return x}
const stamp=alias=>`DATE_FORMAT(${alias}.updated_at,'%Y-%m-%dT%H:%i:%s.%fZ') version`
const tick='updated_at=GREATEST(UTC_TIMESTAMP(6),updated_at+INTERVAL 1 MICROSECOND)'
const current=(item,version)=>check(found(item).version===version,409,'retry')
function money(v,zero=false){
  check(typeof v==='string'&&/^\d{1,8}(\.\d{1,2})?$/.test(v)&&(zero||/[1-9]/.test(v)))
  return v
}
const cents=v=>BigInt(v.split('.')[0])*100n+BigInt((v.split('.')[1]??'').padEnd(2,'0'))
function date(v){
  check(typeof v==='string'&&/^[1-9]\d{3}-\d\d-\d\d$/.test(v)&&Number.isFinite(Date.parse(v))
    && new Date(v).toISOString().slice(0,10)===v)
  return v
}
function page(q){
  const offset=q.offset??'0'
  check(/^\d{1,4}$/.test(offset)&&+offset<=5000)
  return +offset
}
async function list(db,q,sql,args){
  const start=page(q)
  const items=await rows(db,sql+' LIMIT 21 OFFSET '+start,args)
  return {items:items.slice(0,20),next:items.length>20&&start<5000?start+20:null}
}

// The caller holds the actor row lock. A replay returns the original reference only.
async function create(db,user,req,operation,args,sql){
  const key=req.get('Idempotency-Key')
  check(key&&/^[a-zA-Z0-9._:-]{1,128}$/.test(key))
  const hash=createHash('sha256').update(JSON.stringify(args)).digest()
  const old=await one(db,`SELECT request_hash,response_reference FROM idempotency_requests
    WHERE actor_user_id=? AND operation=? AND idempotency_key=? FOR UPDATE`,[user,operation,key])
  if(old){
    check(old.request_hash.equals(hash),409,'idempotency_conflict')
    return {id:old.response_reference}
  }
  await db.execute(sql,[...args,user])
  const {ref}=await one(db,'SELECT CAST(LAST_INSERT_ID() AS CHAR) ref')
  await db.execute(`INSERT INTO idempotency_requests(actor_user_id,operation,idempotency_key,request_hash,
    outcome,response_status,response_reference) VALUES(?,?,?,?,'succeeded',200,?)`,[user,operation,key,hash,ref])
  return {id:ref}
}

const types=['apartment','studio','room','shared_room','house']
const furnishings=['unfurnished','partial','furnished']
const publicFields=`h.listing_id id,h.title_ar title,h.rent_price rent,h.property_type propertyType,
  h.furnishing,DATE_FORMAT(h.available_from,'%Y-%m-%d') availableFrom,
  DATE_FORMAT(h.available_until,'%Y-%m-%d') availableUntil,h.governorate_id governorateId,
  h.neighborhood_id neighborhoodId,n.name_ar neighborhood,g.name_ar governorate`
const locations=`JOIN neighborhoods n ON n.neighborhood_id=h.neighborhood_id
  JOIN governorates g ON g.governorate_id=h.governorate_id`
const ownFields=`SELECT ${publicFields},h.status,h.address_ar address,h.description_ar description,
  ${stamp('h')} FROM housing_listings h ${locations} WHERE h.owner_id=?`

async function housing(db,user,q,key){
  const clauses=['n.is_active=1','g.is_active=1']
  const args=[user]
  const add=(sql,v)=>{clauses.push(sql);args.push(v)}
  if(key)add('h.listing_id=?',id(key))
  else{
    await locality(db,id(q.governorateId),q.neighborhoodId??null)
    add('h.governorate_id=?',q.governorateId)
    if(q.neighborhoodId)add('h.neighborhood_id=?',q.neighborhoodId)
    for(const [k,col,options] of [['propertyType','property_type',types],['furnishing','furnishing',furnishings]]){
      if(q[k]!==undefined){check(options.includes(q[k]));add('h.'+col+'=?',q[k])}
    }
    if(q.minRent!==undefined)add('h.rent_price>=?',money(q.minRent,true))
    if(q.maxRent!==undefined)add('h.rent_price<=?',money(q.maxRent))
    if(q.minRent&&q.maxRent)check(cents(q.minRent)<=cents(q.maxRent))
    if(q.on!==undefined){
      add('h.available_from<=?',date(q.on))
      add('(h.available_until IS NULL OR h.available_until>=?)',q.on)
    }
    if(q.q!==undefined){
      const terms=text(q.q,80).replace(/[أإآ]/g,'ا').replace(/[ـًٌٍَُِّْ]/g,'').match(/[\p{L}\p{N}]+/gu)
      check(terms&&terms.length<=6)
      // Never query search_ar here: it includes the owner's private description.
      for(const term of terms)add(`LOCATE(?,REGEXP_REPLACE(REGEXP_REPLACE(h.title_ar,'[أإآ]','ا'),'[ـًٌٍَُِّْ]',''))>0`,term)
    }
  }
  const sort=q.sort??'recent'
  check(['recent','rent','distance'].includes(sort))
  let distance='NULL'
  const near=[q.lat,q.lon,q.radiusKm].some(v=>v!==undefined)
  if(near||sort==='distance'){
    check([q.lat,q.lon].every(v=>typeof v==='string'&&/^-?\d{1,3}(\.\d{1,10})?$/.test(v))
      &&Math.abs(+q.lat)<=90&&+q.lon> -180&&+q.lon<=180&&/^\d{1,3}$/.test(q.radiusKm)&&+q.radiusKm>=1&&+q.radiusKm<=100)
    distance=`ROUND(ST_Distance_Sphere(n.center,ST_GeomFromText(?,4326))/1000)`
    args.splice(1,0,`POINT(${q.lat} ${q.lon})`)
  }
  if(q.saved!==undefined)check(q.saved==='1')
  const sql=`SELECT ${publicFields},EXISTS(SELECT 1 FROM saved_housing_listings s
    WHERE s.user_id=? AND s.listing_id=h.listing_id) saved,${distance} distanceKm
    FROM public_housing h ${locations} WHERE ${clauses.join(' AND ')}
    HAVING 1 ${near?'AND distanceKm<=?':''} ${q.saved?'AND saved=1':''}
    ORDER BY ${sort==='rent'?'h.rent_price,':sort==='distance'?'distanceKm,':''} h.listing_id DESC`
  if(near)args.push(+q.radiusKm)
  const data=await list(db,q,sql,args)
  for(const item of data.items)item.saved=Boolean(Number(item.saved))
  return key?found(data.items[0]):data
}

async function writable(db,user,key,version){
  const h=await one(db,`SELECT h.status,${stamp('h')} FROM housing_listings h
    WHERE listing_id=? AND owner_id=? FOR UPDATE`,[id(key),user])
  current(h,version)
  check(!['hidden','archived'].includes(h.status),409,'locked_listing')
}
async function writeHome(db,user,req){
  const b=req.body,key=req.params.id
  fields(b,['title','description','address','rent','propertyType','furnishing','governorateId','neighborhoodId',
    'availableFrom','availableUntil',...(key?['version']:[])])
  if(key)await writable(db,user,key,b.version)
  await locality(db,id(b.governorateId),id(b.neighborhoodId))
  const title=text(b.title,180),address=text(b.address,320)
  check(types.includes(b.propertyType)&&furnishings.includes(b.furnishing))
  // The public title is separate from both private fields.
  check(!/[\p{N}@:/\\]/u.test(title)&&!title.toLowerCase().includes(address.toLowerCase()))
  const start=date(b.availableFrom),end=b.availableUntil==null?null:date(b.availableUntil)
  check(!end||end>=start)
  const set=`title_ar=?,description_ar=?,address_ar=?,rent_price=?,property_type=?,furnishing=?,
    governorate_id=?,neighborhood_id=?,location=(SELECT center FROM neighborhoods WHERE neighborhood_id=?),
    available_from=?,available_until=?`
  const args=[title,text(b.description,2000),address,money(b.rent),b.propertyType,b.furnishing,
    b.governorateId,b.neighborhoodId,b.neighborhoodId,start,end]
  if(!key)return create(db,user,req,'housing.create',args,'INSERT INTO housing_listings SET '+set+',owner_id=?')
  await db.execute(`UPDATE housing_listings SET ${set},${tick} WHERE listing_id=? AND owner_id=?`,[...args,key,user])
  return {id:key}
}

async function status(db,user,req){
  const b=req.body,key=req.params.id
  fields(b,['version','status'])
  check(['published','draft','rented','archived'].includes(b.status))
  await writable(db,user,key,b.version)
  if(b.status==='published'){
    const item=await one(db,`SELECT governorate_id,neighborhood_id FROM housing_listings
      WHERE listing_id=? AND (available_until IS NULL OR available_until>=UTC_DATE())`,[key])
    check(item,400,'expired_listing')
    await locality(db,item.governorate_id,item.neighborhood_id)
  }
  await db.execute(`UPDATE housing_listings SET status=?,${tick} WHERE listing_id=? AND owner_id=?`,[b.status,key,user])
  return {id:key,status:b.status}
}

async function saveHome(db,user,req){
  fields(req.body,['saved'])
  const {saved}=req.body,key=id(req.params.id)
  check(typeof saved==='boolean')
  if(saved){
    await housing(db,user,{},key)
    await db.execute(`INSERT INTO saved_housing_listings(user_id,listing_id) VALUES(?,?)
      ON DUPLICATE KEY UPDATE listing_id=listing_id`,[user,key])
  }else await db.execute('DELETE FROM saved_housing_listings WHERE user_id=? AND listing_id=?',[user,key])
  return {saved}
}

const profile=`SELECT r.profile_id id,r.governorate_id governorateId,r.neighborhood_id neighborhoodId,
  r.budget_min minimum,r.budget_max maximum,r.quiet_level quiet,r.preferred_quiet_min quietMin,
  r.preferred_quiet_max quietMax,DATE_FORMAT(r.move_in_date,'%Y-%m-%d') moveIn,r.visibility,${stamp('r')}
  FROM roommate_profiles r WHERE user_id=?`
async function myProfile(db,user){
  const item=await one(db,profile,[user])
  if(item){
    item.self=[];item.preferred=[]
    for(const t of await rows(db,'SELECT tag_id,tag_role FROM roommate_profile_tags WHERE profile_id=? ORDER BY tag_id',[item.id])){
      item[t.tag_role].push(t.tag_id)
    }
  }
  return {item:item??null}
}
async function writeProfile(db,user,{body:b}){
  fields(b,['version','governorateId','neighborhoodId','minimum','maximum','quiet','quietMin','quietMax',
    'moveIn','visibility','self','preferred'])
  const old=await one(db,profile+' FOR UPDATE',[user])
  check((old?.version??null)===b.version,409,'retry')
  await locality(db,id(b.governorateId),id(b.neighborhoodId))
  check(['private','visible','paused'].includes(b.visibility))
  check([b.quiet,b.quietMin,b.quietMax].every(n=>Number.isInteger(n)&&n>=1&&n<=5)&&b.quietMin<=b.quietMax)
  check(cents(money(b.minimum,true))<=cents(money(b.maximum)))
  const set=`governorate_id=?,neighborhood_id=?,budget_min=?,budget_max=?,quiet_level=?,
    preferred_quiet_min=?,preferred_quiet_max=?,move_in_date=?,visibility=?`
  const values=[b.governorateId,b.neighborhoodId,b.minimum,b.maximum,b.quiet,b.quietMin,b.quietMax,date(b.moveIn),b.visibility,user]
  if(old)await db.execute(`UPDATE roommate_profiles SET ${set},${tick} WHERE user_id=?`,values)
  else await db.execute(`INSERT INTO roommate_profiles SET ${set},user_id=?`,values)
  const key=old?.id??(await one(db,profile,[user])).id
  await db.execute('DELETE FROM roommate_profile_tags WHERE profile_id=?',[key])
  for(const role of ['self','preferred']){
    const tags=b[role]
    check(Array.isArray(tags)&&tags.length<=20&&new Set(tags).size===tags.length)
    for(const tag of tags){
      check(await one(db,'SELECT 1 FROM lifestyle_tags WHERE tag_id=? FOR SHARE',[id(tag)]))
      await db.execute('INSERT INTO roommate_profile_tags(profile_id,tag_id,tag_role) VALUES(?,?,?)',[key,tag,role])
    }
  }
  return myProfile(db,user)
}

// Each side must supply every trait explicitly required by the other.
const compatible=(a,b)=>`NOT EXISTS (SELECT 1 FROM roommate_profile_tags need
  WHERE need.profile_id=${a}.profile_id AND need.tag_role='preferred'
  AND NOT EXISTS(SELECT 1 FROM roommate_profile_tags got WHERE got.profile_id=${b}.profile_id
    AND got.tag_role='self' AND got.tag_id=need.tag_id))`
async function matches(db,user,{query:q}){
  const data=await list(db,q,`SELECT h.profile_id id,n.name_ar neighborhood,
    GREATEST(m.budget_min,h.budget_min) minimum,LEAST(m.budget_max,h.budget_max) maximum,
    h.quiet_level quiet,DATE_FORMAT(h.move_in_date,'%Y-%m-%d') moveIn
    FROM roommate_profiles m JOIN visible_roommates h ON h.governorate_id=m.governorate_id
    JOIN roommate_profiles r ON r.profile_id=h.profile_id ${locations}
    JOIN neighborhoods own ON own.neighborhood_id=m.neighborhood_id
    WHERE m.user_id=? AND m.visibility='visible' AND h.profile_id<>m.profile_id
    AND g.is_active=1 AND n.is_active=1 AND own.is_active=1
    AND m.budget_min<=h.budget_max AND h.budget_min<=m.budget_max
    AND h.quiet_level BETWEEN m.preferred_quiet_min AND m.preferred_quiet_max
    AND m.quiet_level BETWEEN r.preferred_quiet_min AND r.preferred_quiet_max
    AND ${compatible('m','h')} AND ${compatible('h','m')}
    ORDER BY (m.neighborhood_id=h.neighborhood_id) DESC,ABS(DATEDIFF(m.move_in_date,h.move_in_date)),h.profile_id`,[user])
  for(const x of data.items){
    x.traits=(await rows(db,`SELECT name_ar FROM lifestyle_tags JOIN roommate_profile_tags USING(tag_id)
      WHERE profile_id=? AND tag_role='self' ORDER BY tag_id`,[x.id])).map(t=>t.name_ar)
    delete x.id
  }
  return data
}

async function budget(db,user,{query:q}){
  const start=date(q.month+'-01'),month=q.month.replace('-','')
  const data=await list(db,q,`SELECT e.expense_id id,e.amount,e.category_id categoryId,c.name_ar category,
    DATE_FORMAT(e.expense_date,'%Y-%m-%d') expenseDate,e.notes_ar notes,${stamp('e')}
    FROM budget_items e JOIN budget_categories c USING(category_id)
    WHERE e.user_id=? AND expense_date>=? AND expense_date<=LAST_DAY(?)
    ORDER BY expense_date DESC,e.expense_id DESC`,[user,start,start])
  data.total=(await one(db,'SELECT total_egp FROM budget_monthly_totals WHERE user_id=? AND year_month_key=?',[user,month]))?.total_egp??'0.00'
  data.categories=await rows(db,`SELECT c.name_ar name,t.total_egp total FROM budget_monthly_categories t
    JOIN budget_categories c USING(category_id) WHERE user_id=? AND year_month_key=? ORDER BY category_id`,[user,month])
  return data
}
async function expense(db,user,req){
  const b=req.body,key=req.params.id,remove=req.method==='DELETE'
  fields(b,[...(key?['version']:[]),...(remove?[]:['categoryId','amount','expenseDate','notes'])])
  if(key)current(await one(db,`SELECT ${stamp('e')} FROM budget_items e
    WHERE user_id=? AND expense_id=? FOR UPDATE`,[user,id(key)]),b.version)
  if(remove){
    await db.execute('DELETE FROM budget_items WHERE user_id=? AND expense_id=?',[user,key])
    return {id:key}
  }
  check(await one(db,'SELECT 1 FROM budget_categories WHERE category_id=? FOR SHARE',[id(b.categoryId)]))
  const args=[b.categoryId,money(b.amount),date(b.expenseDate),b.notes==null?null:text(b.notes,500)]
  const set='category_id=?,amount=?,expense_date=?,notes_ar=?'
  if(!key)return create(db,user,req,'expense.create',args,'INSERT INTO budget_items SET '+set+',user_id=?')
  await db.execute(`UPDATE budget_items SET ${set},${tick} WHERE user_id=? AND expense_id=?`,[...args,user,key])
  return {id:key}
}

export function registerLiving(app,pool){
  const api=express.Router()
  app.use('/api/v1/living',api)
  api.use(rateLimit({windowMs:60000,limit:200,message:{error:{code:'rate_limited'}}}),
    authenticate(pool),allowRoles('user'),express.json({limit:'16kb',inflate:false}))
  function route(method,path,keys,fn){
    api[method](path,async(req,res)=>{
      check(Object.keys(req.query).every(k=>keys.includes(k)&&typeof req.query[k]==='string'))
      const user=req.user.user_id
      res.json(await transaction(pool,async db=>{
        if(method!=='get')check(await one(db,`SELECT 1 FROM users WHERE user_id=? AND role='user'
          AND status='active' AND is_phone_verified=1 FOR UPDATE`,[user]),401,'invalid_session')
        return fn(db,user,req)
      }))
    })
  }
  route('get','/options',[],async db=>({
    tags:await rows(db,'SELECT tag_id id,name_ar name FROM lifestyle_tags ORDER BY tag_id'),
    categories:await rows(db,'SELECT category_id id,name_ar name FROM budget_categories ORDER BY category_id')
  }))
  route('get','/housing',['governorateId','neighborhoodId','minRent','maxRent','propertyType','furnishing',
    'on','q','sort','offset','lat','lon','radiusKm','saved'],(db,u,r)=>housing(db,u,r.query))
  route('get','/housing/mine',['offset'],(db,u,r)=>list(db,r.query,ownFields+' ORDER BY h.listing_id DESC',[u]))
  route('get','/housing/:id',[],(db,u,r)=>housing(db,u,{},r.params.id))
  route('post','/housing',[],writeHome)
  route('put','/housing/:id',[],writeHome)
  route('put','/housing/:id/status',[],status)
  route('put','/housing/:id/saved',[],saveHome)
  route('get','/roommates/me',[],myProfile)
  route('put','/roommates/me',[],writeProfile)
  route('get','/roommates',['offset'],matches)
  route('get','/expenses',['month','offset'],budget)
  route('post','/expenses',[],expense)
  route('put','/expenses/:id',[],expense)
  route('delete','/expenses/:id',[],expense)
}
