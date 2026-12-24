import express from 'express'
import {dirname,join} from 'node:path'
import {fileURLToPath} from 'node:url'
import {registerBooking} from './booking.js'
import {registerCommunity} from './community.js'
import {registerLiving} from './living.js'
import {registerDirectory} from './directory.js'
import { registerAccount } from './account.js'
import { createApp, createPool } from './auth.js'
import { createGmailDeliver } from './mailer.js'
const __dirname=dirname(fileURLToPath(import.meta.url))
const env = process.env
const otpMode = env.OTP_MODE || 'local'
if (env.NODE_ENV !== 'development' || !['local', 'gmail'].includes(otpMode) || !/^[a-f0-9]{64}$/.test(env.OTP_KEY || ''))
  throw Error('Configure development-only OTP delivery (local or gmail) and a random OTP_KEY')
const deliver = otpMode === 'gmail'
  ? createGmailDeliver(env)
  : (id, code, meta) => {
      console.log('Local test challenge', id, 'code', code, meta?.email ? `email ${meta.email}` : '')
    }
const pool = createPool(env)
await pool.query('SELECT challenge_id FROM otp_verifications LIMIT 0')
const [schema]=await pool.query('SELECT 1 FROM schema_migrations WHERE version_no=19 AND applied_at IS NOT NULL')
if(!schema.length)throw Error('Apply V019 before starting the API')
const server = createApp(pool, Buffer.from(env.OTP_KEY,'hex'), deliver, env.WEB_ORIGIN, (app,db)=>{
  app.use('/media/aswan', express.static(join(__dirname, 'data', 'aswan_photos'), { maxAge: '1d', fallthrough: false }))
  registerAccount(app,db);registerDirectory(app,db);registerLiving(app,db);registerCommunity(app,db);registerBooking(app,db,Buffer.from(env.OTP_KEY,'hex'))
}, { requireEmail: otpMode === 'gmail' }).listen(Number(env.PORT || 3000),'127.0.0.1')
server.on('listening',()=>console.log(server.address().port))
