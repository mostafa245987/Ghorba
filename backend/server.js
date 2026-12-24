import {registerLiving} from './living.js'
import {registerDirectory} from './directory.js'
import { registerAccount } from './account.js'
import { createApp, createPool } from './auth.js'
const env = process.env
if (env.NODE_ENV !== 'development' || env.OTP_MODE !== 'local' || !/^[a-f0-9]{64}$/.test(env.OTP_KEY || ''))
  throw Error('Configure development-only local delivery and a random OTP_KEY')
const pool = createPool(env)
await pool.query('SELECT challenge_id FROM otp_verifications LIMIT 0')
const server = createApp(pool, Buffer.from(env.OTP_KEY,'hex'), (id,code) => {
  console.log('Local test challenge',id,'code',code)
},env.WEB_ORIGIN,(app,db)=>{registerAccount(app,db);registerDirectory(app,db);registerLiving(app,db)}).listen(Number(env.PORT || 3000),'127.0.0.1')
server.on('listening',()=>console.log(server.address().port))
