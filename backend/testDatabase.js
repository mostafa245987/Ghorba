import {mkdtempSync,readFileSync,writeFileSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {spawn,execFileSync} from 'node:child_process'
import {randomBytes,createHash} from 'node:crypto'
import {setTimeout as delay} from 'node:timers/promises'
import {once} from 'node:events'
import {createPool} from './auth.js'

// Use only a new private data directory. No application .env is read.
export async function withDatabase(run) {
  const bin=process.env.MYSQL_BIN || 'C:/Program Files/MySQL/MySQL Server 8.0/bin'
  const dir=mkdtempSync(join(tmpdir(),'ghorba-test-'))
  const password=randomBytes(32).toString('hex')
  const port=40000+Math.floor(Math.random()*15000)
  const args=['--no-defaults','--datadir='+join(dir,'data')]
  const init=join(dir,'init.sql')
  let proc,pool
  try {
    execFileSync(join(bin,'mysqld'),[...args,'--initialize-insecure'])
    writeFileSync(init,"ALTER USER 'root'@'localhost' IDENTIFIED BY '"+password+"';\nCREATE DATABASE auth_test;\n")
    proc=spawn(join(bin,'mysqld'),[...args,'--no-monitor','--bind-address=127.0.0.1','--mysqlx=OFF','--port='+port,'--init-file='+init],{windowsHide:true})
    pool=createPool({DB_PUBLIC_KEY:join(dir,"data","public_key.pem"),DB_PORT:port,DB_PASSWORD:password,DB_NAME:'auth_test',DB_USER:'root'})
    for(let i=0;;i++){
      try {await pool.query('SELECT 1');break} catch(e){if(i>100||proc.exitCode!==null)throw e;await delay(200)}
    }
    let sql=''
    for(let i=1;i<=18;i++){
      const data=readFileSync('../database/migrations/V'+String(i).padStart(3,'0')+'.sql')
      sql+="SET @migration_sha=UNHEX('"+createHash('sha256').update(data).digest('hex')+"');\n"+data+'\n'
    }
    execFileSync(join(bin,'mysql'),['--no-defaults','-h127.0.0.1','-P'+port,'-uroot','--default-character-set=utf8mb4','auth_test'],
      {env:{...process.env,MYSQL_PWD:password},input:sql+sql.slice(sql.lastIndexOf('SET @migration_sha=UNHEX('))})
    await pool.query("INSERT INTO governorates(name_ar,center) VALUES ('القاهرة',ST_GeomFromText('POINT(30 31)',4326))")
    const config={DB_PORT:String(port),DB_USER:'root',DB_PASSWORD:password,
      DB_NAME:'auth_test',DB_PUBLIC_KEY:join(dir,'data','public_key.pem')}
    await run(pool,config)
  } finally {
    try {await pool?.query('SHUTDOWN')}catch{}
    await pool?.end()
    await delay(2000)
    if(proc && proc.exitCode===null){const done=once(proc,'exit');proc.kill();await done}
    rmSync(dir,{recursive:true,force:true,maxRetries:12})
  }
}
