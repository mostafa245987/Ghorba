import {registerBooking} from './booking.js'
import {registerCommunity} from './community.js'
import {registerLiving} from './living.js'
import {registerDirectory} from './directory.js'
import { registerAccount } from './account.js'
import { createApp, createPool } from './auth.js'
const env = process.env
if (env.NODE_ENV !== 'development' || env.OTP_MODE !== 'local' || !/^[a-f0-9]{64}$/.test(env.OTP_KEY || ''))
  throw Error('Configure development-only local delivery and a random OTP_KEY')
const pool = createPool(env)
await pool.query('SELECT challenge_id FROM otp_verifications LIMIT 0')
const [schema]=await pool.query('SELECT 1 FROM schema_migrations WHERE version_no=18 AND applied_at IS NOT NULL')
if(!schema.length)throw Error('Apply V018 before starting the API')
const server = createApp(pool, Buffer.from(env.OTP_KEY,'hex'), (id,code) => {
  console.log('Local test challenge',id,'code',code)
},env.WEB_ORIGIN,(app,db)=>{registerAccount(app,db);registerDirectory(app,db);registerLiving(app,db);registerCommunity(app,db);registerBooking(app,db,Buffer.from(env.OTP_KEY,'hex'))}).listen(Number(env.PORT || 3000),'127.0.0.1')
server.on('listening',()=>console.log(server.address().port))
