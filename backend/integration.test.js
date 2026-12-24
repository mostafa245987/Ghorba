import {bookingTests} from './booking.tests.js'
import {seedAswan} from './aswanSeed.js'
import {readFileSync,existsSync} from 'node:fs'
import {registerRoutes} from './routes.js'
import {communityTests} from './community.tests.js'
import {pageOfTwenty} from './pagination.js'
import {livingTests} from './living.tests.js'
import {directoryTests} from './directory.tests.js'
import {registerDirectory} from './directory.js'
import { accountTests } from './account.tests.js'
import {test} from 'node:test'
import assert from 'node:assert/strict'
import {withDatabase} from './testDatabase.js'
import {spawn} from 'node:child_process'
import {randomBytes} from 'node:crypto'
import {once} from 'node:events'
import {createApp,authenticate,allowRoles} from './auth.js'

test('living and moderation pagination respect the last valid offset',()=>{
  const rows=Array.from({length:21},(_,i)=>i)
  assert.equal(pageOfTwenty(rows.slice(0,20),4980).next,null)
  assert.equal(pageOfTwenty(rows,4979).next,4999)
  assert.deepEqual(pageOfTwenty(rows,4980),{items:rows.slice(0,20),next:5000})
  for(let offset=4981;offset<=5000;offset++){
    assert.equal(pageOfTwenty(rows,offset).next,null)
  }
})

test('isolated MySQL 8',async t=>{
  await withDatabase(async (pool,config,replay)=>{
    let server
    try {
      const codes=new Map()
      const origin='http://localhost:7357'
      const app=createApp(pool,randomBytes(32),(id,c)=>codes.set(id,c),origin,(routes,db)=>{
        registerRoutes(routes,db,randomBytes(32))
        routes.get('/api/v1/probe',(req,res)=>res.json({cursor:req.query.cursor}))
        routes.get('/admin',authenticate(db),allowRoles('admin'),(req,res)=>res.json({role:req.user.role}))
        routes.get('/fault',()=>{throw Error('private detail')})
      })
      server=app.listen(0,'127.0.0.1')
      await once(server,'listening')
      async function call(path,body,access,status=200){
        const r=await fetch('http://127.0.0.1:'+server.address().port+'/auth/'+path,{
          method:body?'POST':'GET',headers:{'Content-Type':'application/json',Authorization:'Bearer '+access},
          body:body?JSON.stringify(body):undefined})
        const result=await r.text()
        assert.equal(r.status,status,path+' returned '+r.status)
        if(result)return JSON.parse(result)
      }
      const input={phone:'01000000001',name:"Test O'Neil",governorate:'القاهرة',role:'admin'}
      async function request(data){
        const {challenge}=await call('request',data,null,202)
        return {...data,challenge,code:codes.get(challenge)}
      }
      let session,proof
      await t.test('validation',async()=>{await call('request',{phone:'bad'},null,400)})
      await t.test('registration, binding, no role injection',async()=>{
        proof=await request(input)
        await call('verify',{...proof,name:'other'},null,401)
        session=await call('verify',proof)
        assert.equal(session.user.role,'user')
        assert.equal((await call('me',null,session.accessToken)).full_name,input.name)
      })
      await t.test('team routes share CORS, no-store, authentication, roles and error handling',async()=>{
        async function expectRoute(path,status,body,access,source=origin){
          const headers={Origin:source}
          if(access) headers.Authorization='Bearer '+access
          const response=await fetch('http://127.0.0.1:'+server.address().port+path,{headers})
          assert.equal(response.status,status)
          assert.equal(response.headers.get('cache-control'),'no-store')
          assert.equal(response.headers.get('access-control-allow-origin'),source===origin?origin:null)
          assert.deepEqual(await response.json(),body)
        }
        await expectRoute('/admin',401,{error:{code:'invalid_session'}})
        await expectRoute('/admin',403,{error:{code:'forbidden'}},session.accessToken)
        await expectRoute('/admin',403,{error:{code:'origin_denied'}},session.accessToken,'http://example.invalid')
        await pool.execute("UPDATE users SET role='admin' WHERE user_id=?",[session.user.user_id])
        try {
          await expectRoute('/admin',200,{role:'admin'},session.accessToken)
        } finally {
          await pool.execute("UPDATE users SET role='user' WHERE user_id=?",[session.user.user_id])
        }
        await expectRoute('/unknown',404,{error:{code:'not_found'}})
        await expectRoute('/fault',500,{error:{code:'internal'}})
      })
      await t.test('OTP replay and cooldown',async()=>{
        await call('verify',proof,null,401)
        await call('request',input,null,429)
      })
      await t.test('rotation and logout',async()=>{
        const next=await call('refresh',session)
        await call('refresh',session,null,401)
        await call('me',null,session.accessToken,401)
        await call('logout',{},next.accessToken,204)
        await call('refresh',next,null,401)
      })
      await t.test('login and concurrent consumption',async()=>{
        await pool.query('UPDATE otp_verifications SET created_at=created_at-INTERVAL 40 SECOND, expires_at=expires_at-INTERVAL 40 SECOND')
        const login=await request({phone:input.phone})
        const results=await Promise.allSettled([call('verify',login),call('verify',login)])
        assert.equal(results.filter(r=>r.status==='fulfilled').length,1)
        assert.match(results.find(r=>r.status==='rejected').reason.message,/returned 401/)
      })
      await t.test('attempt limit',async()=>{
        const p=await request({...input,phone:'01000000002'})
        for(let i=0;i<5;i++)await call('verify',{...p,code:p.code==='000000'?'111111':'000000'},null,401)
        await call('verify',p,null,401)
      })
      await t.test('resend invalidates old challenge',async()=>{
        const data={...input,phone:'01000000004'}
        const first=await request(data)
        await pool.execute('UPDATE otp_verifications SET created_at=created_at-INTERVAL 40 SECOND, expires_at=expires_at-INTERVAL 40 SECOND WHERE challenge_id=UNHEX(?)',[first.challenge])
        const second=await request(data)
        await call('verify',first,null,401)
        const pair=await call('verify',second)
        await pool.execute("UPDATE users SET status='suspended' WHERE user_id=?",[pair.user.user_id])
        await call('me',null,pair.accessToken,401)
        await call('refresh',pair,null,401)
      })
      function startServer(){
        const child=spawn(process.execPath,['server.js'],{windowsHide:true,env:{
          ...process.env,NODE_ENV:'development',OTP_MODE:'local',PORT:'0',WEB_ORIGIN:origin,
          OTP_KEY:randomBytes(32).toString('hex'),...config
        }})
        const line=async()=>String((await once(child.stdout,'data',{signal:AbortSignal.timeout(8000)}))[0]).trim()
        return {child,line}
      }
      await t.test('server.js entry point and local delivery',async()=>{
        const {child,line}=startServer()
        try {
          const url='http://127.0.0.1:'+Number(await line())+'/auth/'
          const post=(path,data)=>fetch(url+path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)})
          const delivered=line()
          const data={...input,phone:'01000000005'}
          const response=await post('request',data)
          const output=await delivered
          assert.equal(response.status,202)
          const {challenge}=await response.json()
          assert.equal(output.includes(challenge),true)
          assert.equal((await post('verify',{...data,challenge,code:output.slice(-6)})).status,200)
        } finally {child.kill()}
      })
      await t.test('expiry',async()=>{
        const p=await request({...input,phone:'01000000003'})
        await pool.execute('UPDATE otp_verifications SET created_at=NOW()-INTERVAL 6 MINUTE, expires_at=NOW()-INTERVAL 1 MINUTE WHERE challenge_id=UNHEX(?)',[p.challenge])
        await call('verify',p,null,401)
      })
      await t.test('account query rules stay scoped to account endpoints',async()=>{
        const api='http://127.0.0.1:'+server.address().port+'/api/v1'
        const probe=await fetch(api+'/probe?cursor=next')
        assert.equal(probe.status,200)
        assert.deepEqual(await probe.json(),{cursor:'next'})
        for(const path of ['/me','/governorates','/governorates/1/neighborhoods']){
          assert.equal((await fetch(api+path+'?cursor=next')).status,400)
        }
        assert.equal((await fetch(api+'/governorates?q=Test')).status,200)
      })
      await accountTests(t,pool,'http://127.0.0.1:'+server.address().port,request,call,input)
      await t.test('V019 replay preserves IDs, active flags, geometry and user references',async()=>{
        const snapshot=async()=>(await pool.query(`SELECT governorate_id,name_ar,is_active,ST_AsText(center) pointText,user_id
          FROM governorates LEFT JOIN users USING(governorate_id) ORDER BY governorate_id,user_id`))[0]
        const before=await snapshot()
        replay()
        assert.deepEqual(await snapshot(),before)
      })
      const actors=await directoryTests(t,pool,'http://127.0.0.1:'+server.address().port,request,call,input)
      const peer=await livingTests(t,pool,'http://127.0.0.1:'+server.address().port,request,call,actors)
      await communityTests(t,pool,'http://127.0.0.1:'+server.address().port,actors,peer)
      await bookingTests(t,pool,'http://127.0.0.1:'+server.address().port,request,call,actors,peer)
      const {child,line}=startServer()
      try{
        const base='http://127.0.0.1:'+Number(await line())
        await adapterTests(t,pool,base,origin,actors,peer,replay)
      }finally{child.kill()}
      await t.test('email OTP requires email, delivers to recipient, and never saves before verify',async()=>{
        const sent=[]
        const mailApp=createApp(pool,randomBytes(32),(id,code,meta)=>sent.push({id,code,meta}),origin,null,{requireEmail:true})
        const mailServer=mailApp.listen(0,'127.0.0.1')
        await once(mailServer,'listening')
        try {
          const url='http://127.0.0.1:'+mailServer.address().port+'/auth/'
          const post=(path,body)=>fetch(url+path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)})
          // Missing / invalid email must fail when requireEmail is true
          assert.equal((await post('request',{phone:'01000000019',name:'Email Guard',governorate:'أسوان'})).status,400)
          assert.equal((await post('request',{phone:'01000000019',email:'not-an-email',name:'Email Guard',governorate:'أسوان'})).status,400)
          assert.equal(sent.length,0)
          // Request OTP with valid email
          const data={phone:'01000000019',email:'User@Gmail.com',name:'Email Guard',governorate:'أسوان'}
          const r1=await post('request',data)
          assert.equal(r1.status,202)
          const {challenge}=await r1.json()
          assert.equal(sent.length,1)
          assert.equal(sent[0].meta.email,'user@gmail.com')
          // Before OTP verify: NO row and NO email saved in users table
          const [before]=await pool.execute('SELECT user_id,email FROM users WHERE phone_number=? OR email=?',['+201000000019','user@gmail.com'])
          assert.equal(before.length,0)
          // Wrong code must NOT save email
          const badCode=sent[0].code==='000000'?'111111':'000000'
          assert.equal((await post('verify',{...data,challenge,code:badCode})).status,401)
          assert.equal((await pool.execute('SELECT user_id FROM users WHERE email=?',['user@gmail.com']))[0].length,0)
          // Tampered email must NOT verify and must NOT save either email
          assert.equal((await post('verify',{...data,email:'attacker@gmail.com',challenge,code:sent[0].code})).status,401)
          assert.equal((await pool.execute('SELECT user_id FROM users WHERE email IN (?,?)',['user@gmail.com','attacker@gmail.com']))[0].length,0)
          // Exact OTP + exact email persists normalized email
          const rOk=await post('verify',{...data,challenge,code:sent[0].code})
          assert.equal(rOk.status,200)
          const verified=await rOk.json()
          assert.equal(verified.user.email,'user@gmail.com')
          assert.equal(verified.user.hasPassword,false)
          const [afterVerify]=await pool.execute('SELECT email FROM users WHERE phone_number=?',['+201000000019'])
          assert.equal(afterVerify.length,1)
          assert.equal(afterVerify[0].email,'user@gmail.com')
          // Duplicate email on registration is rejected cleanly
          assert.equal((await post('request',{phone:'01000000018',email:'user@gmail.com',name:'Dup',governorate:'أسوان'})).status,409)
          // Post-OTP password setup & password login (phone OR email)
          assert.equal((await post('password',{password:'StrongPass123'})).status,401)
          const setPw=(pw)=>fetch(url+'password',{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+verified.accessToken},body:JSON.stringify({password:pw})})
          assert.equal((await setPw('short')).status,400)
          const pwOk=await setPw('StrongPass123')
          assert.equal(pwOk.status,200)
          assert.deepEqual(await pwOk.json(),{hasPassword:true})
          const [[storedPw]]=await pool.execute('SELECT password_hash FROM users WHERE phone_number=?',['+201000000019'])
          assert(storedPw.password_hash.toString('utf8').startsWith('scrypt$'))
          assert(!storedPw.password_hash.toString('utf8').includes('StrongPass123'))
          // Exact setup retry succeeds without rotating the stored password.
          assert.equal((await setPw('StrongPass123')).status,200)
          assert.equal((await setPw('DifferentPass456')).status,409)
          const [[afterRetry]]=await pool.execute('SELECT password_hash FROM users WHERE phone_number=?',['+201000000019'])
          assert.deepEqual(afterRetry.password_hash,storedPw.password_hash)
          // Wrong password rejected
          assert.equal((await post('login',{phone:'01000000019',password:'WrongPass999'})).status,401)
          // Login with phone + password
          const loginPhone=await post('login',{phone:'01000000019',password:'StrongPass123'})
          assert.equal(loginPhone.status,200)
          assert.equal((await loginPhone.json()).user.hasPassword,true)
          // Login with email + password
          const loginEmail=await post('login',{email:'User@Gmail.com',password:'StrongPass123'})
          assert.equal(loginEmail.status,200)
          assert.equal((await loginEmail.json()).user.hasPassword,true)
        } finally {
          mailServer.close()
        }
      })
      await t.test('email OTP cannot claim legacy accounts, mismatched or changed recipients',async()=>{
        const [legacy]=await pool.execute("INSERT INTO users(full_name,phone_number,governorate_id,is_phone_verified,status) SELECT ?,?,governorate_id,1,'active' FROM governorates WHERE name_ar=?",['Legacy Fixture','+201000000991',input.governorate])
        const old={user:{user_id:String(legacy.insertId)}}
        const sent=[]
        const mailApp=createApp(pool,randomBytes(32),(id,code,meta)=>sent.push({id,code,meta}),origin,null,{requireEmail:true})
        const mailServer=mailApp.listen(0,'127.0.0.1')
        await once(mailServer,'listening')
        try{
          const url='http://127.0.0.1:'+mailServer.address().port+'/auth/'
          const post=(path,body)=>fetch(url+path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)})
          const age=phone=>pool.execute("UPDATE otp_verifications SET created_at=created_at-INTERVAL 40 SECOND, expires_at=expires_at-INTERVAL 40 SECOND WHERE phone_number=?",[phone])
          const number='+201000000991'
          await age(number)
          const foreign={phone:'01000000991',email:'unbound@example.invalid'}
          const attempted=await post('request',foreign)
          assert.equal(attempted.status,202)
          const blocked=await attempted.json()
          assert.equal(sent.length,0)
          assert.equal((await post('verify',{...foreign,challenge:blocked.challenge,code:'000000'})).status,401)
          const [[unbound]]=await pool.execute('SELECT email FROM users WHERE user_id=?',[old.user.user_id])
          assert.equal(unbound.email,null)
          // Authenticated profile enrollment is a separate operation. Use synthetic fixture only.
          await pool.execute('UPDATE users SET email=? WHERE user_id=?',['owner@example.invalid',old.user.user_id])
          await age(number)
          const wrong=await post('request',foreign)
          assert.equal(wrong.status,202)
          assert.equal(sent.length,0)
          await age(number)
          const bound={phone:foreign.phone,email:'owner@example.invalid'}
          const first=await post('request',bound)
          assert.equal(first.status,202)
          const firstChallenge=(await first.json()).challenge
          assert.equal(sent.length,1)
          assert.equal(sent[0].meta.email,bound.email)
          // The previously delivered code cannot authorize a stale recipient after profile change.
          await pool.execute('UPDATE users SET email=? WHERE user_id=?',['changed@example.invalid',old.user.user_id])
          assert.equal((await post('verify',{...bound,challenge:firstChallenge,code:sent[0].code})).status,401)
          await age(number)
          const current={...bound,email:'changed@example.invalid'}
          const second=await post('request',current)
          assert.equal(second.status,202)
          assert.equal(sent.length,2)
          const secondChallenge=(await second.json()).challenge
          const logged=await post('verify',{...current,challenge:secondChallenge,code:sent[1].code})
          assert.equal(logged.status,200)
          assert.equal((await logged.json()).user.user_id,old.user.user_id)
        }finally{mailServer.close()}
      })
      await t.test('Aswan seed imports idempotently and directory returns scoped metadata',async()=>{
        const seed=JSON.parse(readFileSync(new URL('./data/aswan_seed.json',import.meta.url),'utf8'))
        const one=await seedAswan(pool)
        const repeat=await seedAswan(pool)
        assert.equal(one.insertedPlaces,seed.places.length)
        assert.equal(repeat.insertedPlaces,0)
        assert.equal(repeat.skippedPlaces,seed.places.length)
        const [[count]]=await pool.execute('SELECT COUNT(*) total FROM places WHERE governorate_id=?',[one.governorateId])
        assert.equal(Number(count.total),seed.places.length)
        const localCodes=new Map()
        const local=createApp(pool,randomBytes(32),(id,code)=>localCodes.set(id,code),origin,registerDirectory).listen(0,'127.0.0.1')
        await once(local,'listening')
        try{
          const host='http://127.0.0.1:'+local.address().port
          const post=(path,body)=>fetch(host+'/auth/'+path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)})
          const resident={...input,phone:'01000000992',governorate:seed.governorate_name_ar}
          const req=await post('request',resident)
          assert.equal(req.status,202)
          const {challenge}=await req.json()
          const login=await post('verify',{...resident,challenge,code:localCodes.get(challenge)})
          assert.equal(login.status,200)
          const active=await login.json()
          const first=await fetch(host+'/api/v1/directory/?governorateId='+one.governorateId+'&kind=place',{headers:{Authorization:'Bearer '+active.accessToken}})
          assert.equal(first.status,200)
          const result=await first.json()
          assert(result.items.length>0)
          assert(result.items.every(p=>seed.places.some(s=>s.name_ar===p.name)))
          assert(result.items.every(p=>typeof p.mapsUrl==='string'))
        }finally{local.close()}
        const imagePaths=seed.places.flatMap(p=>[p.image_url,...(p.images??[])]).filter(p=>typeof p==='string'&&p.startsWith('/media/aswan/'))
        assert(imagePaths.length>0)
        assert(imagePaths.every(p=>existsSync(new URL('./data/aswan_photos/'+p.slice('/media/aswan/'.length),import.meta.url))))
      })
    } finally {
      server?.close()
    }
  })
})

async function adapterTests(t,pool,base,origin,{user,admin},peer,replay){
  async function api(path,token=user,body,method=body?'POST':'GET',status=200,key){
    const headers={'Content-Type':'application/json',Authorization:'Bearer '+token}
    if(key)headers['Idempotency-Key']=key
    const response=await fetch(base+path,{method,headers,body:JSON.stringify(body)})
    const data=await response.json()
    if(status===null)return {status:response.status,data}
    assert.equal(response.status,status,method+' '+path+' '+JSON.stringify(data.error))
    return data
  }
  await t.test('PATCH preflight, authentication, input limits and error envelopes',async()=>{
    const path='/bookings/1/cancel'
    const preflight=await fetch(base+path,{method:'OPTIONS',headers:{Origin:origin,
      'Access-Control-Request-Method':'PATCH','Access-Control-Request-Headers':'Authorization, Content-Type'}})
    assert.equal(preflight.status,204)
    assert.equal(preflight.headers.get('access-control-allow-origin'),origin)
    assert.match(preflight.headers.get('access-control-allow-methods'),/\bPATCH\b/)
    for(const url of ['/bookings/my','/community/bookmarks']){
      assert.equal((await api(url,null,undefined,'GET',401)).error.code,'invalid_session')
    }
    await api(path,null,{},'PATCH',401)
    await api('/bookings',user,{description:'x'.repeat(33000)},'POST',413)
    await api('/community/posts',user,{body:'x'.repeat(17000)},'POST',413)
  })
  await t.test('customer aliases reuse booking idempotency, immutable terms and seat release',async()=>{
    const [[ids]]=await pool.query(`SELECT p.provider_id providerId,s.provider_service_id serviceId,
      a.address_id addressId FROM service_providers p JOIN users u ON p.user_id=u.user_id
      JOIN provider_services s USING(provider_id) JOIN user_addresses a ON a.is_default=1
      JOIN users c ON c.user_id=a.user_id WHERE u.phone_number='+201000000026' AND c.phone_number='+201000000023'`)
    const [slot]=await pool.execute(`INSERT INTO provider_slots(provider_id,starts_at,ends_at)
      VALUES(?,NOW()+INTERVAL 40 DAY,NOW()+INTERVAL 40 DAY+INTERVAL 1 HOUR)`,[ids.providerId])
    const body={...ids,slotId:String(slot.insertId),problemCategory:'pipe',description:'Tap leak',
      timingMode:'scheduled',paymentMethod:'cash',photoUrl:'https://example.invalid/before.jpg'}
    const create=(data,status,actor=user)=>api('/bookings',actor,data,'POST',status,'compat-booking')
    for(const bad of [{description:'x'.repeat(201)},{timingMode:'later'},{slotId:null},{userId:'1'}]){
      await create({...body,...bad},400)
    }
    await create(body,404,peer)
    const [{booking},retry]=await Promise.all([create(body,201),create(body,201)])
    assert.equal(retry.booking.id,booking.id)
    assert.equal(booking.photo_url,body.photoUrl)
    assert.equal(booking.problem_category,'pipe')
    await create({...body,photoUrl:null},409)
    const path='/bookings/'+booking.id
    const summary=(await api('/bookings/my')).bookings.find(x=>x.id===booking.id)
    for(const key of ['problem_category','photo_url','description','timing_mode','inspection_fee',
      'address_title','address_details','address_note'])assert.equal(summary[key],booking[key])
    assert(!(await api('/bookings/my',peer)).bookings.some(x=>x.id===booking.id))
    assert.deepEqual((await api(path)).booking,booking)
    assert.equal((await api('/api/v1/booking'+path)).problemDescription,body.description)
    await api(path,peer,undefined,'GET',404)
    const patch={photoUrl:'https://example.invalid/after.jpg'}
    await api(path,peer,patch,'PATCH',404)
    await api(path+'/cancel',peer,{},'PATCH',404)
    await api(path,user,{photoUrl:'file:///private'},'PATCH',400)
    await api(path,user,{description:'x'.repeat(201)},'PATCH',400)
    assert.equal((await api(path,user,{description:'Change'},'PATCH',409)).error.code,'immutable_booking_terms')
    const edited=(await api(path,user,patch,'PATCH')).booking
    assert.equal(edited.photo_url,patch.photoUrl)
    assert.equal(edited.description,body.description)
    assert.equal(edited.history.length,1)
    const cancel=()=>api(path+'/cancel',user,{},'PATCH',null)
    const race=await Promise.all([cancel(),cancel()])
    assert.deepEqual(race.map(r=>r.status).sort(),[200,409])
    assert.equal(race.find(r=>r.status===200).data.booking.status,'cancelled')
    assert.equal((await api(path,user,patch,'PATCH',409)).error.code,'not_pending')
    assert.equal((await api(path+'/cancel',user,{},'PATCH',409)).error.code,'not_pending')
    const result=await api('/api/v1/booking'+path)
    assert.deepEqual(result.history.map(h=>h.toStatus),['pending','cancelled'])
    const [[reservation]]=await pool.execute('SELECT status FROM slot_reservations WHERE booking_id=?',[booking.id])
    assert.equal(reservation.status,'released')
    const {booking:confirmed}=await api('/bookings',user,body,'POST',201,'compat-confirmed')
    await pool.execute("UPDATE service_bookings SET status='confirmed',changed_by_user_id=technician_id WHERE booking_id=?",
      [confirmed.id])
    const confirmedPath='/bookings/'+confirmed.id
    await api(confirmedPath,user,patch,'PATCH',409)
    await api(confirmedPath+'/cancel',user,{},'PATCH',409)
    assert.equal((await api(confirmedPath)).booking.status,'confirmed')
  })
  await t.test('community aliases filter, protect anonymous replies and share canonical votes',async()=>{
    const [[place]]=await pool.query(`SELECT g.name_ar city,n.name_ar district FROM neighborhoods n
      JOIN governorates g USING(governorate_id) WHERE neighborhood_id=1`)
    const body={...place,category:'سكن وإيجارات',title:'Quiet Street',body:'Walking distance'}
    const publish=(data,status)=>api('/community/posts',user,data,'POST',status,'compat-post')
    for(const bad of [{title:' '},{title:'x'.repeat(181)},{category:'unknown'},{body:'a@b'},{district:'missing'}]){
      await publish({...body,...bad},400)
    }
    const {post}=await publish(body,201)
    assert.deepEqual((await publish(body,201)).post,post)
    await publish({...body,title:'Different'},409)
    const path='/community/posts/'+post.id
    const query=new URLSearchParams({...place,category:body.category,search:'quiet'})
    assert.deepEqual((await api('/community/posts?'+query,peer)).posts.map(p=>p.id),[post.id])
    query.set('search','elsewhere')
    assert.deepEqual((await api('/community/posts?'+query)).posts,[])
    const replies=path+'/replies'
    await api(replies,peer,{body:' '},'POST',400,'compat-answer')
    const add=()=>api(replies,peer,{body:'Try this street'},'POST',201,'compat-answer')
    const {reply}=await add()
    assert.equal((await add()).reply.id,reply.id)
    assert.deepEqual((await api(replies,peer)).replies,[reply])
    const thread=await api(path)
    assert.equal(thread.post.replies_count,1)
    assert.equal(thread.replies[0].body,reply.body)
    assert(!/user_id|phone|email|moderator/.test(JSON.stringify(thread)))
    await api(path+'/upvote',user,{},'POST',403)
    const vote=()=>api(path+'/upvote',peer,{})
    assert.deepEqual(await vote(),{isUpvoted:true,upvotesCount:1})
    assert.equal((await api('/api/v1'+path,peer)).post.voted,true)
    assert.deepEqual(await vote(),{isUpvoted:false,upvotesCount:0})
    const race=await Promise.all([vote(),vote()])
    assert.deepEqual(race.map(x=>x.isUpvoted).sort(),[false,true])
    assert.equal((await api(path,peer)).post.upvotes_count,0)
  })
  await t.test('private bookmarks serialize, survive V020 replay and respect moderation',async()=>{
    const {post}=await api('/community/posts',user,{title:'Library',body:'Open today',topic:'study',
      governorateId:'1',neighborhoodId:'1'},'POST',201,'compat-library')
    const path='/community/posts/'+post.id
    const toggle=()=>api(path+'/bookmark',peer,{})
    const saved=async actor=>(await api('/community/bookmarks',actor)).posts
    const race=await Promise.all([toggle(),toggle()])
    assert.deepEqual(race.map(x=>x.isBookmarked).sort(),[false,true])
    assert.deepEqual(await saved(peer),[])
    assert.deepEqual(await toggle(),{isBookmarked:true})
    replay()
    assert.deepEqual((await saved(peer)).map(p=>p.id),[post.id])
    const [[savedRow]]=await pool.execute('SELECT user_id FROM community_bookmarks WHERE post_id=?',[post.id])
    const insert='INSERT INTO community_bookmarks(user_id,post_id) VALUES(?,?)'
    await assert.rejects(pool.execute(insert,[savedRow.user_id,post.id]),{code:'ER_DUP_ENTRY'})
    await assert.rejects(pool.execute(insert,[savedRow.user_id,'0']),{code:'ER_NO_REFERENCED_ROW_2'})
    await assert.rejects(pool.execute(insert,['0',post.id]),{code:'ER_NO_REFERENCED_ROW_2'})
    assert.deepEqual(await saved(user),[])
    assert.equal((await api(path,user)).post.is_bookmarked,false)
    assert.equal((await api(path,peer)).post.is_bookmarked,true)
    await api('/api/v1/community/moderate/post/'+post.id,admin,
      {version:post.version,revision:post.revision,action:'hide',reason:'Fixture'},'PUT')
    assert.deepEqual(await saved(peer),[])
    await api(path,peer,undefined,'GET',404)
    await api(path+'/replies',peer,undefined,'GET',404)
    await api(path+'/replies',peer,{body:'test'},'POST',404,'hidden-reply')
    await api(path+'/bookmark',peer,{},'POST',404)
    await api(path+'/upvote',peer,{},'POST',404)
  })
}
