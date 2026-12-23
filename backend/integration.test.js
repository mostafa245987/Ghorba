import {test} from 'node:test'
import assert from 'node:assert/strict'
import {mkdtempSync,readFileSync,writeFileSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {spawn,execFileSync} from 'node:child_process'
import {randomBytes,createHash} from 'node:crypto'
import {setTimeout as delay} from 'node:timers/promises'
import {once} from 'node:events'
import {createApp,createPool,authenticate,allowRoles} from './auth.js'

test('isolated MySQL 8',async t=>{
  const bin=process.env.MYSQL_BIN || 'C:/Program Files/MySQL/MySQL Server 8.0/bin'
  const dir=mkdtempSync(join(tmpdir(),'ghorba-test-'))
  const password=randomBytes(32).toString('hex')
  const port=40000+Math.floor(Math.random()*15000)
  const args=['--no-defaults','--datadir='+join(dir,'data')]
  const init=join(dir,'init.sql')
  let proc,pool,server
  try {
    execFileSync(join(bin,'mysqld'),[...args,'--initialize-insecure'])
    writeFileSync(init,"ALTER USER 'root'@'localhost' IDENTIFIED BY '"+password+"';\nCREATE DATABASE auth_test;\n")
    proc=spawn(join(bin,'mysqld'),[...args,'--no-monitor','--bind-address=127.0.0.1','--mysqlx=OFF','--port='+port,'--init-file='+init],{windowsHide:true})
    pool=createPool({DB_PUBLIC_KEY:join(dir,"data","public_key.pem"),DB_PORT:port,DB_PASSWORD:password,DB_NAME:'auth_test',DB_USER:'root'})
    for(let i=0;;i++){
      try {await pool.query('SELECT 1');break} catch(e){if(i>100||proc.exitCode!==null)throw e;await delay(200)}
    }
    let sql=''
    for(let i=1;i<=17;i++){
      const data=readFileSync('../database/migrations/V'+String(i).padStart(3,'0')+'.sql')
      sql+="SET @migration_sha=UNHEX('"+createHash('sha256').update(data).digest('hex')+"');\n"+data+'\n'
    }
    execFileSync(join(bin,'mysql'),['--no-defaults','-h127.0.0.1','-P'+port,'-uroot','--default-character-set=utf8mb4','auth_test'],
      {env:{...process.env,MYSQL_PWD:password},input:sql})
    await pool.query("INSERT INTO governorates(name_ar,center) VALUES ('القاهرة',ST_GeomFromText('POINT(30 31)',4326))")
    const codes=new Map()
    const origin='http://localhost:7357'
    const app=createApp(pool,randomBytes(32),(id,c)=>codes.set(id,c),origin,(routes,db)=>{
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
        OTP_KEY:randomBytes(32).toString('hex'),DB_PORT:String(port),DB_USER:'root',
        DB_PASSWORD:password,DB_NAME:'auth_test',DB_PUBLIC_KEY:join(dir,'data','public_key.pem')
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
  } finally {
    server?.close()
    try {await pool?.query('SHUTDOWN')}catch{}
    await pool?.end()
    await delay(2000)
    if(proc && proc.exitCode===null){const done=once(proc,'exit');proc.kill();await done}
    rmSync(dir,{recursive:true,force:true,maxRetries:12})
  }
})
