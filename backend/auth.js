import {readFileSync} from 'node:fs'
import express from 'express'
import mysql from 'mysql2/promise'
import { rateLimit } from 'express-rate-limit'
import { createHash, createHmac, randomBytes, randomInt, timingSafeEqual } from 'node:crypto'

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
const profile = 'u.user_id,u.full_name,u.phone_number,u.role,g.name_ar AS governorate'
const active = "u.status='active' AND u.is_phone_verified=1"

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
    req.user = user
    req.sessionId = session_id
    next()
  }
}
export const allowRoles = (...roles) => (req, res, next) => {
  check(roles.includes(req.user?.role), 403, 'forbidden')
  next()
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
  return { user, accessToken, refreshToken }
}

export function createApp(pool, key, deliver, origin, registerRoutes) {
  check(Buffer.isBuffer(key) && key.length === 32 && typeof deliver === 'function')
  const mac = (...parts) => createHmac('sha256', key).update(JSON.stringify(parts)).digest()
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
    const {phone, name = '', governorate = ''} = req.body ?? {}
    check(typeof phone === 'string' && /^(?:0|\+20)1[0125]\d{8}$/.test(phone))
    const number = phone.replace(/^0/, '+20')
    check(typeof name === 'string' && name.length <= 160 && typeof governorate === 'string' && governorate.length <= 100)
    check((!name && !governorate) || (name.trim() && governorate.trim()))
    const challenge = randomBytes(16).toString('hex')
    const code = String(randomInt(1000000)).padStart(6,'0')
    const send = await transaction(pool, async db => {
      const recent = await one(db, `SELECT COUNT(*) AS total,
        MAX(created_at)>NOW(6)-INTERVAL 30 SECOND AS cooling FROM otp_verifications
        WHERE phone_number=? AND created_at>NOW(6)-INTERVAL 1 HOUR FOR UPDATE`, [number])
      check(!Number(recent.cooling) && recent.total < 5, 429, 'rate_limited')
      const user = await one(db, 'SELECT user_id,status,is_phone_verified FROM users WHERE phone_number=? FOR UPDATE',[number])
      if (name) check(await one(db,'SELECT governorate_id FROM governorates WHERE name_ar=? AND is_active=1',[governorate]),400,'unknown_governorate')
      await db.execute(`UPDATE otp_verifications SET invalidated_at=NOW(6)
        WHERE phone_number=? AND purpose IN ('register','login') AND open_guard=1`,[number])
      const purpose = user ? 'login' : 'register'
      await db.execute(`INSERT INTO otp_verifications
        (challenge_id,user_id,phone_number,purpose,code_hash,key_version,expires_at)
        VALUES (UNHEX(?),?,?,?,?,1,NOW(6)+INTERVAL 5 MINUTE)`,
      [challenge,user?.user_id ?? null,number,purpose,mac(challenge,number,purpose,name,governorate,code)])
      return user ? user.status === 'active' && user.is_phone_verified : !!name
    })
    if (send) await deliver(challenge, code)
    res.status(202).json({challenge})
  })
  app.post('/auth/verify', limit(25), async (req,res) => {
    const {challenge,code,name='',governorate=''} = req.body ?? {}
    check(typeof challenge==='string' && /^[a-f0-9]{32}$/.test(challenge) &&
      typeof code==='string' && /^\d{6}$/.test(code) && typeof name==='string' && typeof governorate==='string')
    const result = await transaction(pool, async db => {
      const row = await one(db,`SELECT * FROM otp_verifications WHERE challenge_id=UNHEX(?)
        AND purpose IN ('register','login') AND open_guard=1 AND attempts<5
        AND expires_at>NOW(6) FOR UPDATE`,[challenge])
      if (!row) return null
      const expected = mac(challenge,row.phone_number,row.purpose,name,governorate,code)
      if (!timingSafeEqual(row.code_hash,expected) || (!name && !row.user_id)) {
        await db.execute('UPDATE otp_verifications SET attempts=attempts+1 WHERE challenge_id=?',[row.challenge_id])
        return null
      }
      const [update] = await db.execute(`UPDATE otp_verifications SET verified_at=NOW(6)
        WHERE challenge_id=? AND expires_at>NOW(6)`,[row.challenge_id])
      if (!update.affectedRows) return null
      let id = row.user_id
      if (!id) {
        const [insert] = await db.execute(`INSERT INTO users
          (full_name,phone_number,governorate_id,is_phone_verified,status)
          SELECT ?,?,governorate_id,1,'active' FROM governorates WHERE name_ar=? AND is_active=1`,
        [name.trim(),row.phone_number,governorate])
        check(insert.affectedRows,400,'unknown_governorate')
        id = insert.insertId
      } else {
        check(await one(db,`SELECT user_id FROM users u WHERE user_id=? AND phone_number=?
          AND ${active} FOR UPDATE`,[id,row.phone_number]),401,'invalid_code')
      }
      return issueSession(db,id)
    })
    check(result,401,'invalid_code')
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
