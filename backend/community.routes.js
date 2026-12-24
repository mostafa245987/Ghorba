import {authenticatedRouter,check,one} from './auth.js'
import {fields,id,text} from './account.js'
import {bookmarkedPosts,feed,lockContent,lockVote,readPost,readReply,thread,write} from './community.js'

const categories=new Map([
  ['سكن وإيجارات','housing'],
  ['صنايعية وفنيين','services'],
  ['أفضل مطاعم','restaurants']
])
const labels=new Map([...categories].map(([label,key])=>[key,label]))

function topicOf(input){
  check(input.category===undefined||input.topic===undefined)
  if(input.category===undefined)return input.topic
  check(categories.has(input.category))
  return categories.get(input.category)
}

async function location(db,input,viewer){
  check(input.city===undefined||input.governorateId===undefined)
  check(input.district===undefined||input.neighborhoodId===undefined)
  let {governorateId,neighborhoodId}=input
  if(governorateId===undefined){
    const gov=await one(db,'SELECT governorate_id FROM governorates WHERE name_ar=? AND is_active=1',
      [input.city===undefined?viewer.governorate:text(input.city,100)])
    check(gov,400,'invalid_location')
    governorateId=gov.governorate_id
  }
  if(input.district!==undefined){
    const district=await one(db,`SELECT neighborhood_id FROM neighborhoods
      WHERE governorate_id=? AND name_ar=? AND is_active=1`,[id(governorateId),text(input.district,120)])
    check(district,400,'invalid_location')
    neighborhoodId=district.neighborhood_id
  }
  return {governorateId,neighborhoodId}
}

function card(post){
  return {...post,category:labels.get(post.topic)??post.topic,upvotes_count:post.votes,
    replies_count:post.answers,is_upvoted:post.voted}
}

async function list(db,user,req){
  const q=req.query
  check(q.search===undefined||q.q===undefined)
  const query={...await location(db,q,req.user),offset:q.offset,q:q.search||q.q,
    topic:q.category==='الكل'?q.topic:topicOf(q)}
  const {items,next}=await feed(db,user,{query},true)
  return {posts:items.map(card),next}
}

async function publish(db,user,req){
  const b=req.body
  fields(b,['title','body','category','topic','city','district','governorateId','neighborhoodId'])
  const body={...await location(db,b,req.user),title:b.title,body:b.body??b.title,topic:topicOf(b)}
  const result=await write(db,user,{body,params:req.params,get:name=>req.get(name)},true)
  await lockContent(db,'post',result.id)
  return {message:'Post published',post:card(await readPost(db,user,result.id,true))}
}

async function discussion(db,user,req){
  const {post,items,next}=await thread(db,user,req,true)
  return {post:card(post),replies:items,next}
}

async function reply(db,user,req){
  const result=await write(db,user,req)
  return {reply:await readReply(db,user,req.params.id,result.id)}
}

function toggle(bookmark){
  const table=bookmark?'community_bookmarks':'post_votes'
  return async(db,user,{params,body})=>{
    check(body===undefined||(body&&!Array.isArray(body)&&!Object.keys(body).length))
    const key=id(params.id)
    if(bookmark)await lockContent(db,'post',key)
    else await lockVote(db,user,'post',key)
    const [removed]=await db.execute(`DELETE FROM ${table} WHERE user_id=? AND post_id=?`,[user,key])
    const added=removed.affectedRows===0
    if(added)await db.execute(`INSERT INTO ${table}(user_id,post_id) VALUES(?,?)`,[user,key])
    if(bookmark)return {isBookmarked:added}
    return {isUpvoted:added,upvotesCount:(await readPost(db,user,key)).votes}
  }
}

export function createCommunityRouter(pool,throttle){
  const {api,route}=authenticatedRouter(pool,'16kb',throttle)
  route('get','/posts',['search','category','district','city','governorateId','neighborhoodId','topic','q','offset'],list)
  route('post','/posts',[],publish,undefined,201)
  route('get','/posts/:id',['offset'],discussion)
  route('get','/posts/:id/replies',['offset'],async(db,user,req)=>{
    const {replies,next}=await discussion(db,user,req)
    return {replies,next}
  })
  route('post','/posts/:id/replies',[],reply,undefined,201)
  route('post','/posts/:id/upvote',[],toggle(false))
  route('post','/posts/:id/bookmark',[],toggle(true))
  route('get','/bookmarks',['offset'],async(db,user,req)=>{
    const {items,next}=await bookmarkedPosts(db,user,req.query)
    return {posts:items.map(card),next}
  })
  return api
}
