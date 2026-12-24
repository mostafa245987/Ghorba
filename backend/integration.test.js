import {bookingTests} from './booking.tests.js'
import {registerBooking} from './booking.js'
import {communityTests} from './community.tests.js'
import {registerCommunity} from './community.js'
import {pageOfTwenty} from './pagination.js'
import {livingTests} from './living.tests.js'
import {registerLiving} from './living.js'
import {directoryTests} from './directory.tests.js'
import {registerDirectory} from './directory.js'
import { registerAccount } from './account.js'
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
        registerAccount(routes,db)
        registerDirectory(routes,db)
        registerLiving(routes,db)
        registerCommunity(routes,db)
        registerBooking(routes,db,randomBytes(32))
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
      await t.test('server.js entry point and local delivery',async()=>{
        const child=spawn(process.execPath,['server.js'],{windowsHide:true,env:{
          ...process.env,NODE_ENV:'development',OTP_MODE:'local',PORT:'0',
          OTP_KEY:randomBytes(32).toString('hex'),...config
        }})
        try {
          const line=async()=>String((await once(child.stdout,'data',{signal:AbortSignal.timeout(8000)}))[0]).trim()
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
    } finally {
      server?.close()
    }
  })
})
