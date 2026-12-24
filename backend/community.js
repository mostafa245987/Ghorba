import {authenticatedRouter,check,one} from './auth.js'
import {fields,id,text,locality} from './account.js'
import {create} from './create.js'
import {pageOfTwenty} from './pagination.js'

const topics=['housing','transport','services','study','general']
const categories=['safety','misleading','abuse','spam','fake_review','other']
const columns={provider:'provider_id',place:'place_id',housing:'housing_listing_id',
  booking:'booking_id',post:'post_id',answer:'answer_id',review:'review_id'}
const active="u.status='active' AND u.is_phone_verified=1"
const found=x=>{check(x,404,'not_found');return x}
const stamp=a=>`DATE_FORMAT(${a}.updated_at,'%Y-%m-%dT%H:%i:%s.%fZ') version`
const rows=async(db,sql,args)=>(await db.execute(sql,args))[0]
async function page(db,q,sql,args){
  const offset=q.offset??'0'
  check(/^\d{1,4}$/.test(offset)&&+offset<=5000)
  return pageOfTwenty(await rows(db,sql+' LIMIT 21 OFFSET '+Number(offset),args),+offset)
}
function safe(value,max){
  const s=text(value,max)
  check(!/@|(?:\p{Nd}[\p{P}\p{Z}\p{Cf}+()]*){7}/u.test(s.normalize('NFKC')),400,'private_contact')
  return s
}
const local=`JOIN governorates g ON g.governorate_id=p.governorate_id AND g.is_active=1
  JOIN neighborhoods n ON n.neighborhood_id=p.neighborhood_id AND n.is_active=1`
function common(a,kind){
  const key=kind+'_id'
  return `${a}.${key} id,${a}.body_ar body,${a}.user_id=? mine,${stamp(a)},
    ${a}.moderation_revision revision,DATE_FORMAT(${a}.created_at,'%Y-%m-%dT%H:%i:%sZ') created,
    EXISTS(SELECT 1 FROM ${kind}_votes v WHERE v.${key}=${a}.${key} AND v.user_id=?) voted,
    (SELECT COUNT(*) FROM ${kind}_votes v JOIN users u USING(user_id)
     WHERE v.${key}=${a}.${key} AND ${active}) votes`
}
const postRead=extended=>`SELECT ${common('p','post')},
  ${extended?'g.name_ar city,n.name_ar district,b.post_id IS NOT NULL is_bookmarked,':''}
  p.is_pinned marked,p.title_ar title,p.topic_tag topic,
  n.name_ar neighborhood,(SELECT COUNT(*) FROM community_answers a JOIN users u USING(user_id)
   WHERE a.post_id=p.post_id AND a.status='active' AND ${active}) answers
  FROM community_posts p JOIN users u USING(user_id) ${local}
  ${extended?'LEFT JOIN community_bookmarks b ON b.post_id=p.post_id AND b.user_id=?':''}
  WHERE p.status='active' AND ${active}`
function present(item){
  if('is_bookmarked' in item)item.is_bookmarked=Boolean(Number(item.is_bookmarked))
  for(const key of ['mine','voted','marked'])item[key]=Boolean(Number(item[key]))
  for(const key of ['answers','votes'])if(key in item)item[key]=Number(item[key])
  return item
}
export async function feed(db,user,{query:q},extended=false){
  await locality(db,id(q.governorateId),q.neighborhoodId??null)
  let sql=postRead(extended)+' AND p.governorate_id=?'
  const args=extended?[user,user,user,q.governorateId]:[user,user,q.governorateId]
  if(q.neighborhoodId){sql+=' AND p.neighborhood_id=?';args.push(q.neighborhoodId)}
  if(q.topic!==undefined){check(topics.includes(q.topic)||(extended&&q.topic==='restaurants'));sql+=' AND p.topic_tag=?';args.push(q.topic)}
  if(q.q!==undefined){
    const terms=text(q.q,80).replace(/[أإآ]/g,'ا').replace(/[ـًٌٍَُِّْ]/g,'').match(/[\p{L}\p{N}]+/gu)
    check(terms&&terms.length<=6)
    for(const term of terms){sql+=' AND LOCATE(?,p.search_ar)>0';args.push(term)}
  }
  const data=await page(db,q,sql+' ORDER BY p.is_pinned DESC,p.created_at DESC,p.post_id DESC',args)
  data.items.forEach(present)
  return data
}
export async function bookmarkedPosts(db,user,q){
  const data=await page(db,q,postRead(true)+`
    AND b.post_id IS NOT NULL ORDER BY b.created_at DESC,p.post_id DESC`,[user,user,user])
  data.items.forEach(present)
  return data
}
export async function readPost(db,user,key,extended=false){
  return present(found(await one(db,postRead(extended)+' AND p.post_id=?',
    extended?[user,user,user,id(key)]:[user,user,id(key)])))
}
const answerRead=`SELECT ${common('a','answer')},a.is_verified_local_best marked
    FROM community_answers a JOIN users u USING(user_id) WHERE a.post_id=? AND a.status='active'
    AND ${active}`
export async function readReply(db,user,post,key){
  return present(found(await one(db,answerRead+' AND a.answer_id=?',[user,user,post,key])))
}
export async function thread(db,user,{params,query},extended=false){
  const key=id(params.id)
  const post=await readPost(db,user,key,extended)
  const data=await page(db,query,answerRead+` ORDER BY a.is_verified_local_best DESC,a.created_at,a.answer_id`,[user,user,key])
  data.items.forEach(present)
  return {post,...data}
}

// Always lock the parent before an answer, including votes, reports and best selection.
export async function lockContent(db,kind,key,moderate=false){
  check(['post','answer'].includes(kind))
  const post=kind==='post'?id(key):found(await one(db,'SELECT post_id FROM community_answers WHERE answer_id=?',[id(key)])).post_id
  const target=found(await one(db,`SELECT p.user_id,p.status,p.is_pinned marked,p.moderation_revision revision,${stamp('p')}
    FROM community_posts p JOIN users u USING(user_id) ${local} WHERE post_id=? AND ${active} FOR UPDATE`,[post]))
  found(target.status==='active'||(moderate&&kind==='post'))
  if(kind==='post')return target
  const answer=found(await one(db,`SELECT a.user_id,a.status,a.post_id,a.is_verified_local_best marked,
    a.moderation_revision revision,${stamp('a')} FROM community_answers a JOIN users u USING(user_id)
    WHERE a.answer_id=? AND a.post_id=? AND ${active} FOR UPDATE`,[key,post]))
  found(answer.status==='active'||moderate)
  return answer
}
export async function write(db,user,req,extended=false){
  const b=req.body,key=req.params.id
  if(key){
    fields(b,['body'])
    await lockContent(db,'post',key)
    return create(db,user,req,'answer.create',[key,safe(b.body,3000)],
      'INSERT INTO community_answers(post_id,body_ar,user_id) VALUES(?,?,?)',true)
  }
  fields(b,['title','topic','body','governorateId','neighborhoodId'])
  check(topics.includes(b.topic)||(extended&&b.topic==='restaurants'))
  await locality(db,id(b.governorateId),id(b.neighborhoodId))
  return create(db,user,req,'post.create',[safe(b.title,180),b.topic,safe(b.body,3000),b.governorateId,b.neighborhoodId],
    'INSERT INTO community_posts(title_ar,topic_tag,body_ar,governorate_id,neighborhood_id,user_id) VALUES(?,?,?,?,?,?)',true)
}
async function edit(db,user,{params:{kind,id:key},body:b}){
  const item=await lockContent(db,kind,key)
  found(item.user_id===user)
  const post=kind==='post'
  fields(b,post?['body','title','version']:['body','version'])
  check(!item.marked&&b.version===item.version,409,'retry')
  await db.execute(`UPDATE community_${kind}s SET body_ar=?,${post?'title_ar=?,':''}
    updated_at=GREATEST(NOW(6),updated_at+INTERVAL 1 MICROSECOND) WHERE ${kind}_id=? AND user_id=?`,
    [safe(b.body,3000),...(post?[safe(b.title,180)]:[]),key,user])
  return {id:key}
}
export async function lockVote(db,user,kind,key){
  const item=await lockContent(db,kind,key)
  check(item.user_id!==user,403,'forbidden')
}
async function vote(db,user,{params:{kind,id:key},body:b}){
  fields(b,['voted']);check(typeof b.voted==='boolean')
  await lockVote(db,user,kind,key)
  await db.execute(b.voted?`INSERT INTO ${kind}_votes(user_id,${kind}_id) VALUES(?,?) ON DUPLICATE KEY UPDATE user_id=user_id`:
    `DELETE FROM ${kind}_votes WHERE user_id=? AND ${kind}_id=?`,[user,key])
  return b
}

async function report(db,user,req){
  const b=req.body
  fields(b,['kind','targetId','category','description'])
  const kind=b.kind,key=id(b.targetId)
  check(typeof kind==='string'&&Object.hasOwn(columns,kind)&&categories.includes(b.category))
  check(b.category!=='fake_review'||kind==='review')
  let provider
  if(kind==='post'||kind==='answer')await lockContent(db,kind,key)
  else if(kind==='booking')found(await one(db,`SELECT 1 FROM service_bookings WHERE booking_id=?
    AND ? IN (user_id,technician_id) FOR SHARE`,[key,user]))
  else if(kind==='place')found(await one(db,`SELECT 1 FROM places p ${local} WHERE place_id=? FOR SHARE`,[key]))
  else if(kind==='housing')found(await one(db,`SELECT 1 FROM housing_listings p JOIN users u ON u.user_id=p.owner_id
    ${local} WHERE listing_id=? AND p.status='published' AND ${active}
    AND (available_until IS NULL OR available_until>=UTC_DATE()) FOR SHARE`,[key]))
  else{
    provider=kind==='review'?found(await one(db,`SELECT r.provider_id FROM provider_reviews r
      JOIN users u ON u.user_id=r.user_id WHERE r.review_id=? AND ${active} FOR SHARE`,[key])).provider_id:key
    found(await one(db,`SELECT 1 FROM service_providers p JOIN users u USING(user_id) ${local}
      WHERE p.provider_id=? AND verification_status='approved' AND ${active} FOR SHARE`,[provider]))
  }
  const review=kind==='review'
  return create(db,user,req,'report.'+kind,[key,...(review?[provider]:[]),b.category,safe(b.description,2000)],
    `INSERT INTO moderation_reports(${columns[kind]},${review?'provider_id,':''}category,description,reporter_user_id)
      VALUES(?,${review?'?,':''}?,?,?)`,true)
}
const targets=['review','provider','place','housing','booking','post','answer']
async function reports(db,user,req,admin){
  const q=req.query
  const args=[]
  let filter='1'
  if(!admin){filter='reporter_user_id=?';args.push(user)}
  if(q.status!==undefined){
    check(['open','under_review','resolved','dismissed'].includes(q.status))
    filter+=' AND status=?';args.push(q.status)
  }
  const data=await page(db,q,`SELECT report_id id,status,revision,category,description,
    CASE ${targets.map(t=>`WHEN ${columns[t]} IS NOT NULL THEN '${t}'`).join(' ')} END kind,
    COALESCE(${targets.map(t=>columns[t]).join(',')}) targetId
    FROM moderation_reports WHERE ${filter} ORDER BY ${admin?'status,report_id':'report_id DESC'}`,args)
  if(admin)for(const x of data.items){
    const kind=x.kind
    if(['post','answer','housing'].includes(kind)){
      const house=kind==='housing'
      x.target=await one(db,`SELECT p.status,p.moderation_revision revision,${stamp('p')},
        ${house?'p.title_ar':kind==='post'?"CONCAT(p.title_ar,' • ',p.body_ar)":'p.body_ar'} content,
        ${house?'0':kind==='post'?'p.is_pinned':'p.is_verified_local_best'} marked
        FROM ${house?'housing_listings':'community_'+kind+'s'} p WHERE ${house?'listing_id':columns[kind]}=?`,[x.targetId])
    }else if(kind==='review'){
      x.target=await one(db,'SELECT rating,comment_ar content FROM provider_reviews WHERE review_id=?',[x.targetId])
    }
  }
  return data
}
async function step(db,user,{params,body:b}){
  fields(b,['revision','status','reason'])
  const key=id(params.id)
  const old=found(await one(db,'SELECT status,revision FROM moderation_reports WHERE report_id=? FOR UPDATE',[key]))
  const start=old.status==='open'
  check(old.revision===b.revision&&(start?b.status==='under_review':
    old.status==='under_review'&&['resolved','dismissed'].includes(b.status)),409,'retry')
  // V015 stamps the review time, revision and Arabic start reason and journals once.
  if(start)check(b.reason===undefined)
  await db.execute(`UPDATE moderation_reports SET status=?,reviewed_by_admin_id=?,resolution_note=? WHERE report_id=?`,
    [b.status,user,start?null:text(b.reason,500),key])
  return {status:b.status,revision:b.revision+1}
}
async function moderate(db,user,{params:{kind,id:key},body:b}){
  fields(b,['revision','version','action','reason'])
  const house=kind==='housing',post=kind==='post'
  const old=house?found(await one(db,`SELECT h.status,h.moderation_revision revision,${stamp('h')}
    FROM housing_listings h WHERE listing_id=? FOR UPDATE`,[id(key)])):await lockContent(db,kind,key,true)
  check(old.revision===b.revision&&old.version===b.version,409,'retry')
  const actions=house?{hide:'hidden',restore:'draft'}:{hide:'hidden',restore:'active',delete:'deleted'}
  const change=typeof b.action==='string'&&Object.hasOwn(actions,b.action)
  const marker=post?'is_pinned':'is_verified_local_best'
  let set
  if(change){
    check(b.action==='restore'?old.status==='hidden':house?old.status==='published':old.status==='active',409,'retry')
    set=`status='${actions[b.action]}'${house?'':','+marker+'=0'}`
  }else{
    check(!house&&(post?['pin','unpin']:['best','unbest']).includes(b.action))
    const mark=['pin','best'].includes(b.action)
    check(old.status==='active'&&Boolean(old.marked)!==mark,409,'retry')
    if(mark&&!post)check(!await one(db,'SELECT 1 FROM community_answers WHERE best_for_post=? FOR UPDATE',[old.post_id]),409,'retry')
    set=marker+'='+(mark?1:0)
  }
  await db.execute(`UPDATE ${house?'housing_listings':'community_'+kind+'s'} SET ${set},
    moderator_id=?,moderation_revision=moderation_revision+1,moderation_reason=?
    WHERE ${house?'listing_id':columns[kind]}=?`,[user,text(b.reason,500),key])
  return {revision:b.revision+1}
}
export function registerCommunity(app,pool,throttle){
  const {api,route}=authenticatedRouter(pool,'16kb',throttle)
  app.use('/api/v1/community',api)
  route('get','/posts',['governorateId','neighborhoodId','topic','q','offset'],feed)
  route('get','/posts/:id',['offset'],thread)
  route('post','/posts',[],write)
  route('post','/posts/:id/answers',[],write)
  route('patch','/items/:kind/:id',[],edit)
  route('put','/items/:kind/:id/vote',[],vote)
  route('post','/reports',[],report)
  route('get','/reports',['status','offset'],reports)
  route('get','/queue',['status','offset'],(db,user,req)=>reports(db,user,req,true),['admin'])
  route('put','/queue/:id',[],step,['admin'])
  route('put','/moderate/:kind/:id',[],moderate,['admin'])
}
