import {registerRoutes} from './routes.js'
import { createApp, createPool } from './auth.js'
import { createGmailDeliver } from './mailer.js'
const env = process.env
const otpMode = env.OTP_MODE || 'local'
if (env.NODE_ENV !== 'development' || !['local', 'gmail'].includes(otpMode) || !/^[a-f0-9]{64}$/.test(env.OTP_KEY || ''))
  throw Error('Configure development-only OTP delivery (local or gmail) and a random OTP_KEY')
const deliver = otpMode === 'gmail'
  ? createGmailDeliver(env)
  : (id, code, meta) => {
      console.log('Local test challenge', id, 'code', code)
    }
const pool = createPool(env)
await pool.query('SELECT challenge_id FROM otp_verifications LIMIT 0')
const [schema]=await pool.query('SELECT 1 FROM schema_migrations WHERE version_no=20 AND applied_at IS NOT NULL')
if(!schema.length)throw Error('Apply V020 before starting the API')
const key=Buffer.from(env.OTP_KEY,'hex')
const server = createApp(pool,key,deliver,env.WEB_ORIGIN,
  (app,db)=>registerRoutes(app,db,key),{requireEmail:otpMode==='gmail'}).listen(Number(env.PORT || 3000),'127.0.0.1')
server.on('listening',()=>console.log(server.address().port))
