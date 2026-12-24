import assert from 'node:assert/strict'

export async function communityTests(t,pool,base,{user,admin},peer){
  async function api(path,token=user,body,method=body?'PUT':'GET',code=200,key){
    const headers={Authorization:'Bearer '+token,'Content-Type':'application/json'}
    if(key)headers['Idempotency-Key']=key
    const response=await fetch(base+'/api/v1/community/'+path,{headers,method,body:method==='GET'?undefined:JSON.stringify(body)})
    const data=await response.json()
    if(!code)return response.status
    assert.equal(response.status,code,path+' '+JSON.stringify(data.error))
    return data
  }
  const add=(path,body,key,actor=user,status=200)=>api(path,actor,body,'POST',status,key)
  const question={title:'أين المكتبة',topic:'study',body:'سؤال تجريبي',governorateId:'1',neighborhoodId:'1'}
  const feed='posts?governorateId=1'
  const twice=async fn=>{const [a,b]=await Promise.all([fn(),fn()]);assert.deepEqual(a,b);return a}
  const detail=()=>api('posts/1')
  const report=(kind,targetId)=>({kind,targetId,description:'Synthetic concern',category:'safety'})
  const action=(item,action)=>({version:item.version,revision:item.revision,action,reason:'Fixture moderation'})
  await t.test('community active locality, normalized search, private contacts and retry binding',async()=>{
    await api(feed,null,null,'GET',401)
    for(const extra of [{userId:'1'},{isPinned:true},{title:'٠١٠ ٠٠٠٠ ٠٠٠٠'},{body:'a@b'},{neighborhoodId:'2'},{topic:'x'}])
      await add('posts',{...question,...extra},'bad',peer,400)
    await twice(()=>add('posts',question,'first'))
    await add('posts',{...question,title:'other'},'first',user,409)
    const data=await api(feed+'&q=ايـن&topic=study&neighborhoodId=1',peer)
    assert.equal(data.items.length,1)
    assert.equal(data.items[0].mine,false)
    assert(!/user_id|phone|email|moderator|authorId/.test(JSON.stringify(data)))
    assert.deepEqual((await api(feed+'&offset=1')).items,[])
    await api(feed+'&offset=5001',user,null,'GET',400)
  })
  await t.test('owner edits enforce versions, answer create and explicit votes repeat safely',async()=>{
    const {post}=await detail()
    const edit={version:post.version,title:'تعديل',body:'سؤال'}
    await api('items/post/1',peer,edit,'PATCH',404)
    await api('items/post/1',user,edit,'PATCH')
    await api('items/post/1',user,edit,'PATCH',409)
    await twice(()=>add('posts/1/answers',{body:'إجابة'},'answer',peer))
    await add('posts/1/answers',{body:'ثانية'},'answer2',peer)
    for(const [kind,actor] of [['post',peer],['answer',user]]){
      await twice(()=>api('items/'+kind+'/1/vote',actor,{voted:true}))
    }
    const data=await detail()
    assert.equal(data.post.votes,1)
    assert.equal(data.post.answers,2)
    assert.equal(data.items[0].votes,1)
    await twice(()=>api('items/answer/1/vote',user,{voted:false}))
    assert.equal((await detail()).items[0].votes,0)
    await api('items/post/1/vote',user,{voted:true},'PUT',403)
  })
  await t.test('one best per parent, pin and audit guards survive competing decisions',async()=>{
    const {post,items}=await detail()
    await api('moderate/post/1',peer,action(post,'pin'),'PUT',403)
    await api('moderate/post/1',admin,action(post,'pin'))
    await api('moderate/post/1',admin,action(post,'hide'),'PUT',409)
    const statuses=await Promise.all(items.map(a=>api('moderate/answer/'+a.id,admin,action(a,'best'),'PUT',0)))
    assert.deepEqual(statuses.sort(),[200,409])
    const data=await detail()
    assert.equal(data.items.filter(a=>a.marked).length,1)
    assert.equal(data.post.marked,true)
    const a=data.items[0]
    await api('items/answer/'+a.id,peer,{body:'replace',version:a.version},'PATCH',409)
    await api('moderate/answer/'+a.id,admin,action(a,'unbest'))
  })
  await t.test('report isolation, single visible target, booking membership and immutable journals',async()=>{
    const b=report('answer','1')
    await twice(()=>add('reports',b,'one'))
    await add('reports',{...b,providerId:'1'},'bad',peer,400)
    await add('reports',report('booking','1'),'booking',user,404)
    await add('reports',report('place','1'),'place')
    await add('reports',report('provider','1'),'provider')
    await add('reports',report('housing','2'),'housing')
    await add('reports',report('housing','1'),'archived',user,404)
    await add('reports',report('review','999'),'review',peer,404)
    assert.deepEqual((await api('reports',peer)).items,[])
    await api('queue',peer,null,'GET',403)
    const queue=await api('queue',admin)
    assert(!/reporter|user_id|phone|email/.test(JSON.stringify(queue)))
    const key=queue.items.find(x=>x.kind==='answer').id
    const path='queue/'+key
    const start={revision:0,status:'under_review'}
    await api(path,user,start,'PUT',403)
    await api(path,admin,{revision:0,status:'resolved',reason:'x'},'PUT',409)
    const race=await Promise.all([1,2].map(()=>api(path,admin,start,'PUT',0)))
    assert.deepEqual(race.sort(),[200,409])
    const close={revision:1,status:'resolved',reason:'Reviewed'}
    await api(path,admin,{...close,reason:''},'PUT',400)
    await api(path,admin,close)
    await api(path,admin,close,'PUT',409)
    assert.equal((await api('reports?status=resolved')).items[0].id,key)
    const [logs]=await pool.execute('SELECT actor_admin_id,target_revision FROM moderation_audit_logs WHERE report_id=? ORDER BY target_revision',[key])
    assert.deepEqual(logs.map(x=>x.target_revision),[1,2])
    assert.equal(logs[0].actor_admin_id,(await pool.query("SELECT user_id FROM users WHERE phone_number='+201000000022'"))[0][0].user_id)
    await assert.rejects(pool.execute("UPDATE moderation_audit_logs SET reason='x' WHERE report_id=?",[key]),{sqlState:'45000'})
    const home=queue.items.find(x=>x.kind==='housing')
    await api('moderate/housing/2',admin,action(home.target,'hide'))
    await add('reports',report('housing','2'),'hidden',peer,404)
  })
  await t.test('V018 exact review FK, provider correspondence and target immutability',async()=>{
    const [[{total}]]=await pool.query('SELECT COUNT(*) total FROM schema_migrations WHERE applied_at IS NOT NULL')
    assert.equal(Number(total),20)
    // Complete the isolated booking following the V012 test fixture. No demo reviews.
    const [[{booking_id:key}]]=await pool.query("SELECT booking_id FROM service_bookings WHERE booking_code='TEST'")
    await pool.execute("UPDATE service_bookings SET status='confirmed',changed_by_user_id=101 WHERE booking_id=?",[key])
    await pool.execute("UPDATE service_bookings SET status='en_route' WHERE booking_id=?",[key])
    await pool.execute("INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(?,REPEAT('z',32),1,NOW(6)+INTERVAL 10 MINUTE)",[key])
    await pool.execute('UPDATE booking_pins SET consumed_at=NOW(6) WHERE booking_id=?',[key])
    for(const status of ['inspecting','completed'])await pool.execute('UPDATE service_bookings SET status=? WHERE booking_id=?',[status,key])
    await pool.execute('INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) SELECT booking_id,user_id,provider_id,5,JSON_ARRAY() FROM service_bookings WHERE booking_id=?',[key])
    const {id}=await add('reports',{...report('review','1'),category:'fake_review'},'exact')
    const item=(await api('queue',admin)).items.find(x=>x.id===id)
    assert.equal(item.kind,'review')
    assert.equal(item.targetId,'1')
    const insert="INSERT INTO moderation_reports(reporter_user_id,provider_id,review_id,category,description) VALUES(101,?,1,'test','test')"
    await assert.rejects(pool.execute(insert,['2']),{code:'ER_NO_REFERENCED_ROW_2'})
    await assert.rejects(pool.execute(insert,[null]),{code:'ER_CHECK_CONSTRAINT_VIOLATED'})
    await assert.rejects(pool.execute("UPDATE moderation_reports SET review_id=NULL,status='under_review',reviewed_by_admin_id=102 WHERE report_id=?",[id]),{sqlState:'45000'})
    await api('queue/'+id,admin,{status:'under_review',revision:0})
    await api('queue/'+id,admin,{status:'dismissed',revision:1,reason:'Test'})
  })
  await t.test('hidden parents block pending votes, answers and reports; revoked authors disappear',async()=>{
    const toggle=status=>pool.execute("UPDATE users SET status=? WHERE phone_number='+201000000025'",[status])
    await toggle('disabled')
    assert.equal((await detail()).post.answers,0)
    await add('reports',report('answer','1'),'disabled',user,404)
    await toggle('active')
    const db=await pool.getConnection()
    try{
      await db.beginTransaction()
      await db.query("UPDATE community_posts SET status='hidden',is_pinned=0,moderator_id=102,moderation_reason='test',moderation_revision=moderation_revision+1 WHERE post_id=1")
      const waiting=Promise.all([api('items/answer/1/vote',user,{voted:true},'PUT',404),
        add('reports',report('answer','1'),'hidden-parent',peer,404),
        add('posts/1/answers',{body:'test'},'hidden-answer',admin,404)])
      await new Promise(resolve=>setTimeout(resolve,40))
      await db.commit()
      await waiting
    }finally{await db.rollback();db.release()}
    assert.equal((await api(feed)).items.length,0)
    await api('posts/1',peer,null,'GET',404)
  })
}
