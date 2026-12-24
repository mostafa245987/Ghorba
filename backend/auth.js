import {readFileSync} from 'node:fs'
import {promisify} from 'node:util'
import express from 'express'
import mysql from 'mysql2/promise'
import { rateLimit } from 'express-rate-limit'
import { createHash, createHmac, randomBytes, randomInt, scrypt, timingSafeEqual } from 'node:crypto'

const scryptAsync = promisify(scrypt)
const DUMMY_SALT = '00000000000000000000000000000000'

async function hashPassword(password) {
  const salt = randomBytes(16).toString('hex')
  const derived = await scryptAsync(password, salt, 64)
  return Buffer.from(`scrypt$${salt}$${derived.toString('hex')}`, 'utf8')
}

async function verifyPassword(password, stored) {
  if (!stored) {
    await scryptAsync(password, DUMMY_SALT, 64)
    return false
  }
  const raw = Buffer.isBuffer(stored) ? stored.toString('utf8') : String(stored)
  const parts = raw.split('$')
  if (parts.length !== 3 || parts[0] !== 'scrypt') {
    await scryptAsync(password, DUMMY_SALT, 64)
    return false
  }
  const [, salt, hex] = parts
  const expected = Buffer.from(hex, 'hex')
  if (expected.length !== 64) {
    await scryptAsync(password, DUMMY_SALT, 64)
    return false
  }
  const actual = await scryptAsync(password, salt, 64)
  return timingSafeEqual(actual, expected)
}

export function createPool(env) {
  if (!env.DB_USER || !env.DB_NAME || !env.DB_PASSWORD) throw Error('Missing DB configuration')
  return mysql.createPool({
    host: '127.0.0.1', port: Number(env.DB_PORT || 3306),
    database: env.DB_NAME, user: env.DB_USER, password: env.DB_PASSWORD,
    serverPublicKey: env.DB_PUBLIC_KEY ? readFileSync(env.DB_PUBLIC_KEY) : undefined,
    timezone: 'Z', decimalNumbers: false, supportBigNumbers: true, bigNumberStrings: true,
    connectionLimit: 8, queueLimit: 64
  })
}

const token = () => randomBytes(32).toString('hex')
const digest = value => createHash('sha256').update(value).digest()
export function check(ok, status = 400, code = 'invalid_input') {
  if (!ok) throw Object.assign(Error(code), { status, publicCode: code })
}
function credential(value) {
  check(typeof value === 'string' && /^[a-f0-9]{64}$/.test(value), 401, 'invalid_session')
  return digest(value)
}
export async function transaction(pool, fn) {
  const db = await pool.getConnection()
  try {
    await db.query("SET time_zone='+00:00'")
    await db.beginTransaction()
    const result = await fn(db)
    await db.commit()
    return result
  } catch (error) {
    await db.rollback()
    throw error
  } finally {
    db.release()
  }
}
export async function one(db, sql, args) {
  return (await db.execute(sql, args))[0][0]
}
const profile = 'u.user_id,u.full_name,u.phone_number,u.email,u.role,(u.password_hash IS NOT NULL) AS hasPassword,g.name_ar AS governorate'
const active = "u.status='active' AND u.is_phone_verified=1"

function mapUser(row) {
  return { ...row, hasPassword: Boolean(Number(row.hasPassword)) }
}

function normalizeEmail(value) {
  if (value === undefined || value === null || value === '') return ''
  check(typeof value === 'string' && value.length <= 254, 400, 'invalid_email')
  const email = value.trim().toLowerCase()
  check(/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email), 400, 'invalid_email')
  return email
}

export function authenticate(pool) {
  return async (req, res, next) => {
    const hash = credential(/^Bearer ([a-f0-9]{64})$/.exec(req.get('authorization'))?.[1])
    const row = await one(pool, `SELECT s.session_id,access_expires_at<=UTC_TIMESTAMP(6) AS expired,${profile} FROM auth_sessions s
      JOIN users u USING(user_id) JOIN governorates g USING(governorate_id)
      WHERE access_token_hash=? AND revoked_at IS NULL
      AND s.expires_at>UTC_TIMESTAMP(6) AND ${active}`, [hash])
    check(row, 401, 'invalid_session')
    const { session_id, expired, ...user } = row
    if (Number(expired)) {
      res.set('X-Session-Expired','1')
      check(false,401,'invalid_session')
    }
    req.user = mapUser(user)
    req.sessionId = session_id
    next()
  }
}
export const allowRoles = (...roles) => (req, res, next) => {
  check(roles.includes(req.user?.role), 403, 'forbidden')
  next()
}

export function apiLimit(){
  return rateLimit({windowMs:60000,limit:180,message:{error:{code:'rate_limited'}}})
}

export function authenticatedRouter(pool,limit,throttle=apiLimit()){
  const api=express.Router()
  api.use(throttle,authenticate(pool),express.json({limit,inflate:false}))
  function route(method,path,keys,fn,roles=['user','provider','admin'],status=200){
    api[method](path,allowRoles(...roles),async(req,res)=>{
      check(Object.keys(req.query).every(k=>keys.includes(k)&&typeof req.query[k]==='string'))
      const user=req.user.user_id
      const data=await transaction(pool,async db=>{
        if(method!=='get'){
          check(await one(db,`SELECT 1 FROM users u WHERE user_id=? AND role=? AND ${active} FOR UPDATE`,
            [user,req.user.role]),401,'invalid_session')
        }
        return fn(db,user,req)
      })
      res.status(status).json(data)
    })
  }
  return {api,route}
}

async function issueSession(db, userId, sessionId = null) {
  const accessToken = token(), refreshToken = token()
  if (sessionId) {
    await db.execute(`UPDATE auth_sessions SET access_token_hash=?,
      access_expires_at=LEAST(expires_at,NOW(6)+INTERVAL 15 MINUTE) WHERE session_id=?`,
    [digest(accessToken), sessionId])
  } else {
    sessionId = randomBytes(16)
    await db.execute(`INSERT INTO auth_sessions
      (session_id,user_id,access_token_hash,access_expires_at,expires_at)
      VALUES (?,?,?,NOW(6)+INTERVAL 15 MINUTE,NOW(6)+INTERVAL 30 DAY)`,
    [sessionId, userId, digest(accessToken)])
  }
  await db.execute(`INSERT INTO session_refresh_tokens(session_id,token_hash,expires_at)
    SELECT session_id,?,expires_at FROM auth_sessions WHERE session_id=?`, [digest(refreshToken), sessionId])
  const user = await one(db, `SELECT ${profile} FROM users u JOIN governorates g USING(governorate_id)
    WHERE user_id=? AND ${active}`, [userId])
  check(user, 401, 'invalid_session')
  return { user: mapUser(user), accessToken, refreshToken }
}

export function createApp(pool, key, deliver, origin, registerRoutes, options = {}) {
  const { requireEmail = false } = options
  check(Buffer.isBuffer(key) && key.length === 32 && typeof deliver === 'function')
  const mac = (...parts) => createHmac('sha256', key).update(JSON.stringify([requireEmail ? 'email-otp' : 'local-otp', ...parts])).digest()
  const app = express()
  app.disable('x-powered-by')
  app.use((req, res, next) => {
    res.set('Cache-Control', 'no-store')
    if (req.get('Origin')) {
      check(origin && origin === req.get('Origin'), 403, 'origin_denied')
      res.set({'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers':'Content-Type, Authorization, Idempotency-Key', 'Access-Control-Expose-Headers':'X-Session-Expired',
        'Access-Control-Allow-Methods':'GET, POST, PATCH, PUT, DELETE, OPTIONS'})
      if (req.method === 'OPTIONS') return res.sendStatus(204)
    }
    next()
  })
  const limit = n => rateLimit({ windowMs: 60000, limit: n,
    message: {error:{code:'rate_limited'}} })
  app.use('/auth', limit(80), express.json({limit:'4kb'}))
  app.post('/auth/request', limit(15), async (req, res) => {
    const {phone, email = '', name = '', governorate = ''} = req.body ?? {}
    check(typeof phone === 'string' && /^(?:0|\+20)1[0125]\d{8}$/.test(phone))
    const number = phone.replace(/^0/, '+20')
    const mail = normalizeEmail(email)
    if (requireEmail) check(mail, 400, 'invalid_email')
    check(typeof name === 'string' && name.length <= 160 && typeof governorate === 'string' && governorate.length <= 100)
    check((!name && !governorate) || (name.trim() && governorate.trim()))
    const challenge = randomBytes(16).toString('hex')
    const code = String(randomInt(1000000)).padStart(6,'0')
    const delivery = await transaction(pool, async db => {
      const recent = await one(db, `SELECT COUNT(*) AS total,
        MAX(created_at)>NOW(6)-INTERVAL 30 SECOND AS cooling FROM otp_verifications
        WHERE phone_number=? AND created_at>NOW(6)-INTERVAL 1 HOUR FOR UPDATE`, [number])
      check(!Number(recent.cooling) && recent.total < 5, 429, 'rate_limited')
      const user = await one(db, 'SELECT user_id,email,status,is_phone_verified FROM users WHERE phone_number=? FOR UPDATE',[number])
      if (name) {
        check(await one(db,'SELECT governorate_id FROM governorates WHERE name_ar=? AND is_active=1',[governorate]),400,'unknown_governorate')
      }
      if (!user && mail) {
        check(!(await one(db,'SELECT user_id FROM users WHERE email=? LIMIT 1',[mail])),409,'email_in_use')
      }
      await db.execute(`UPDATE otp_verifications SET invalidated_at=NOW(6)
        WHERE phone_number=? AND purpose IN ('register','login') AND open_guard=1`,[number])
      const purpose = user ? 'login' : 'register'
      // Never persist email before OTP verification succeeds. It is bound only via HMAC.
      await db.execute(`INSERT INTO otp_verifications
        (challenge_id,user_id,phone_number,purpose,code_hash,key_version,expires_at)
        VALUES (UNHEX(?),?,?,?,?,1,NOW(6)+INTERVAL 5 MINUTE)`,
      [challenge,user?.user_id ?? null,number,purpose,mac(challenge,number,purpose,name,governorate,mail,code)])
      if (user) {
        const storedEmail = user.email ? String(user.email).trim().toLowerCase() : ''
        // Email delivery must never claim an existing phone-only account.
        // Only a recipient already bound to the account can receive its sign-in OTP.
        const emailMatches = requireEmail
          ? Boolean(storedEmail && mail === storedEmail)
          : (!storedEmail || !mail || storedEmail === mail)
        return {
          send: Boolean(user.status === 'active' && user.is_phone_verified && emailMatches),
          email: requireEmail ? storedEmail : (storedEmail || mail),
          purpose,
        }
      }
      return { send: Boolean(name), email: mail, purpose }
    })
    if (delivery.send) {
      try {
        await deliver(challenge, code, { email: delivery.email, purpose: delivery.purpose, phone: number })
      } catch (err) {
        // Invalidate the challenge so a failed delivery cannot be retried/leaked.
        await pool.execute('UPDATE otp_verifications SET invalidated_at=NOW(6) WHERE challenge_id=UNHEX(?)', [challenge]).catch(() => {})
        check(false, 502, 'email_send_failed')
      }
    }
    res.status(202).json({challenge})
  })
  app.post('/auth/verify', limit(25), async (req,res) => {
    const {challenge,code,email='',name='',governorate=''} = req.body ?? {}
    check(typeof challenge==='string' && /^[a-f0-9]{32}$/.test(challenge) &&
      typeof code==='string' && /^\d{6}$/.test(code) && typeof name==='string' && typeof governorate==='string')
    const mail = normalizeEmail(email)
    const result = await transaction(pool, async db => {
      const row = await one(db,`SELECT * FROM otp_verifications WHERE challenge_id=UNHEX(?)
        AND purpose IN ('register','login') AND open_guard=1 AND attempts<5
        AND expires_at>NOW(6) FOR UPDATE`,[challenge])
      if (!row) return null
      if (requireEmail && row.user_id) {
        const owner = await one(db, 'SELECT email FROM users WHERE user_id=? AND phone_number=? FOR UPDATE', [row.user_id,row.phone_number])
        const bound = owner?.email ? String(owner.email).trim().toLowerCase() : ''
        if (!bound || mail !== bound) return null
      }
      if (requireEmail && !mail) return null
      const expected = mac(challenge,row.phone_number,row.purpose,name,governorate,mail,code)
      if (!timingSafeEqual(row.code_hash,expected) || (!name && !row.user_id)) {
        await db.execute('UPDATE otp_verifications SET attempts=attempts+1 WHERE challenge_id=?',[row.challenge_id])
        return null
      }
      const [update] = await db.execute(`UPDATE otp_verifications SET verified_at=NOW(6)
        WHERE challenge_id=? AND expires_at>NOW(6)`,[row.challenge_id])
      if (!update.affectedRows) return null
      let id = row.user_id
      if (!id) {
        try {
          const [insert] = await db.execute(`INSERT INTO users
            (full_name,phone_number,email,governorate_id,is_phone_verified,status)
            SELECT ?,?,?,governorate_id,1,'active' FROM governorates WHERE name_ar=? AND is_active=1`,
          [name.trim(),row.phone_number,mail || null,governorate])
          check(insert.affectedRows,400,'unknown_governorate')
          id = insert.insertId
        } catch (err) {
          if (err.code === 'ER_DUP_ENTRY') check(false, 409, 'email_in_use')
          throw err
        }
      } else {
        const current = await one(db,`SELECT user_id,email FROM users u WHERE user_id=? AND phone_number=?
          AND ${active} FOR UPDATE`,[id,row.phone_number])
        check(current,401,'invalid_code')
        // Never bind a new email during existing-account OTP sign-in.
        // An authenticated owner may manage their profile separately.
      }
      return issueSession(db,id)
    })
    check(result,401,'invalid_code')
    res.json(result)
  })
  app.post('/auth/password', limit(20), authenticate(pool), async (req, res) => {
    const { password } = req.body ?? {}
    check(typeof password === 'string' && password.length >= 8 && password.length <= 128, 400, 'weak_password')
    const hash = await hashPassword(password)
    await transaction(pool, async db => {
      const account = await one(db, "SELECT password_hash FROM users WHERE user_id=? AND status='active' AND is_phone_verified=1 FOR UPDATE", [req.user.user_id])
      check(account,401,'invalid_session')
      if (account.password_hash !== null) {
        // This endpoint is for initial setup, not a password reset. Exact retry is safe.
        check(await verifyPassword(password,account.password_hash),409,'password_already_set')
        return
      }
      await db.execute('UPDATE users SET password_hash=? WHERE user_id=?',[hash,req.user.user_id])
    })
    res.json({ hasPassword: true })
  })
  app.post('/auth/login', limit(20), async (req, res) => {
    const { phone = '', email = '', password } = req.body ?? {}
    check(typeof password === 'string' && password.length >= 1 && password.length <= 128, 400, 'invalid_input')
    const mail = normalizeEmail(email)
    let row = null
    if (mail) {
      row = await one(pool, `SELECT user_id,password_hash,status,is_phone_verified FROM users WHERE email=? LIMIT 1`, [mail])
    } else if (typeof phone === 'string' && phone.trim()) {
      check(/^(?:0|\+20)1[0125]\d{8}$/.test(phone.trim()), 400, 'invalid_input')
      const number = phone.trim().replace(/^0/, '+20')
      row = await one(pool, `SELECT user_id,password_hash,status,is_phone_verified FROM users WHERE phone_number=? LIMIT 1`, [number])
    } else {
      check(false, 400, 'invalid_input')
    }
    const ok = await verifyPassword(password, row?.password_hash ?? null)
    check(ok && row && row.status === 'active' && Number(row.is_phone_verified) === 1, 401, 'invalid_credentials')
    const result = await transaction(pool, db => issueSession(db, row.user_id))
    res.json(result)
  })
  app.post('/auth/refresh', async (req,res) => {
    const hash = credential(req.body?.refreshToken)
    res.json(await transaction(pool, async db => {
      const row = await one(db,`SELECT t.token_id,s.session_id,s.user_id FROM session_refresh_tokens t
        JOIN auth_sessions s USING(session_id) JOIN users u USING(user_id)
        WHERE token_hash=? AND consumed_at IS NULL AND revoked_at IS NULL AND ${active}
        AND t.expires_at>NOW(6) AND s.expires_at>NOW(6) FOR UPDATE`,[hash])
      check(row,401,'invalid_session')
      await db.execute('UPDATE session_refresh_tokens SET consumed_at=NOW(6) WHERE token_id=?',[row.token_id])
      return issueSession(db,row.user_id,row.session_id)
    }))
  })
  app.get('/auth/me',authenticate(pool),(req,res)=>res.json(req.user))
  app.post('/auth/logout',authenticate(pool),async (req,res)=>{
    await pool.execute('UPDATE auth_sessions SET revoked_at=UTC_TIMESTAMP(6) WHERE session_id=?',[req.sessionId])
    res.sendStatus(204)
  })
  registerRoutes?.(app, pool)
  app.use((req,res)=>res.status(404).json({error:{code:'not_found'}}))
  app.use((err,req,res,next)=>{
    if (err.publicCode) return res.status(err.status).json({error:{code:err.publicCode}})
    if (err.status >=400 && err.status<500) return res.status(err.status).json({error:{code:'invalid_input'}})
    if (['ER_LOCK_DEADLOCK','ER_DUP_ENTRY'].includes(err.code)) return res.status(409).json({error:{code:'retry'}})
    res.status(500).json({error:{code:'internal'}})
  })
  return app
}
