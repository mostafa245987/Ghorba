import {project} from './projection.js'
import express from 'express'
import { rateLimit } from 'express-rate-limit'
import { createHash } from 'node:crypto'
import { authenticate, check, one, transaction } from './auth.js'

function id(value) {
  check(typeof value === 'string' && /^[1-9]\d{0,19}$/.test(value)
    && BigInt(value) <= 18446744073709551615n)
  return value
}

function text(value, max) {
  check(typeof value === 'string' && value.trim() && [...value.trim()].length <= max
    && !/[\u0000-\u001f]/.test(value))
  return value.trim()
}

function fields(body, allowed) {
  check(body && typeof body === 'object' && !Array.isArray(body))
  const keys = Object.keys(body)
  check(keys.length && keys.every(k => allowed.includes(k)))
}

async function locality(db, gov, district) {
  check(await one(db, 'SELECT 1 FROM governorates WHERE governorate_id=? AND is_active=1 FOR SHARE',
    [id(gov)]), 400, 'invalid_location')
  if (district !== null) {
    check(await one(db, `SELECT 1 FROM neighborhoods WHERE governorate_id=?
      AND neighborhood_id=? AND is_active=1 FOR SHARE`, [gov,id(district)]), 400, 'invalid_location')
  }
}

const profile = `SELECT u.user_id AS id, full_name AS fullName, phone_number AS phone,
  DATE_FORMAT(u.created_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS createdAt,
  DATE_FORMAT(u.updated_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS updatedAt,
  email, role, is_phone_verified AS verified, u.governorate_id AS governorateId,
  u.neighborhood_id AS neighborhoodId, g.name_ar AS governorate, n.name_ar AS neighborhood
  FROM users u JOIN governorates g USING(governorate_id)
  LEFT JOIN neighborhoods n ON n.neighborhood_id=u.neighborhood_id WHERE u.user_id=?`

async function getProfile(db, user) {
  const row = await one(db, profile, [user])
  return {...row, verified: Boolean(row.verified)}
}

const addressQuery = `SELECT address_id AS id, governorate_id AS governorateId,
  neighborhood_id AS neighborhoodId, label, street_details AS streetDetails,
  building, floor_no AS floor, apartment, landmark_notes AS landmarkNotes,
  ST_Latitude(location) AS latitude, ST_Longitude(location) AS longitude,
  is_default AS isDefault FROM user_addresses WHERE user_id=?`
const address = row => ({...row, isDefault: Boolean(row.isDefault)})
const editable = ['governorateId','neighborhoodId','label','streetDetails','building',
  'floor','apartment','landmarkNotes','latitude','longitude']

async function owned(db, user, key, missing = 404) {
  const row = await one(db, addressQuery+' AND address_id=? FOR UPDATE', [user,id(key)])
  check(row, missing, missing === 404 ? 'not_found' : 'address_deleted')
  return address(row)
}

function values(data) {
  const {latitude: lat = null, longitude: lon = null} = data
  check((lat === null && lon === null) || (Number.isFinite(lat) && Math.abs(lat) <= 90
    && Number.isFinite(lon) && lon > -180 && lon <= 180))
  const optional = (v, max = 30) => v == null ? null : text(v, max)
  return [id(data.governorateId), id(data.neighborhoodId), text(data.label,100),
    text(data.streetDetails,300), optional(data.building), optional(data.floor),
    optional(data.apartment), optional(data.landmarkNotes,255),
    lat === null ? null : `POINT(${lon} ${lat})`]
}

const setAddress = `governorate_id=?,neighborhood_id=?,label=?,street_details=?,
  building=?,floor_no=?,apartment=?,landmark_notes=?,
  location=ST_GeomFromText(?,4326,'axis-order=long-lat')`

async function createAddress(db, user, req) {
  fields(req.body, [...editable,'isDefault'])
  const key = req.get('Idempotency-Key')
  check(key && /^[a-zA-Z0-9._:-]{1,128}$/.test(key),400,'invalid_key')
  const data = values(req.body)
  const makeDefault = req.body.isDefault ?? false
  check(req.body.isDefault === undefined || typeof req.body.isDefault === 'boolean')
  const hash = createHash('sha256').update(JSON.stringify([...data,makeDefault])).digest()
  const prev = await one(db,`SELECT request_hash,response_reference FROM idempotency_requests
    WHERE actor_user_id=? AND operation='address.create' AND idempotency_key=? FOR UPDATE`,[user,key])
  if (prev) {
    check(prev.request_hash.equals(hash),409,'idempotency_conflict')
    return owned(db,user,prev.response_reference,409)
  }
  await locality(db,data[0],data[1])
  if (makeDefault) await clearDefault(db,user)
  await db.execute('INSERT INTO user_addresses SET user_id=?,is_default=?,'+setAddress,
    [user,makeDefault,...data])
  const {keyId} = await one(db,'SELECT CAST(LAST_INSERT_ID() AS CHAR) AS keyId',[])
  await db.execute(`INSERT INTO idempotency_requests
    (actor_user_id,operation,idempotency_key,request_hash,outcome,response_status,response_reference)
    VALUES (?,'address.create',?,?,'succeeded',201,?)`,[user,key,hash,keyId])
  return owned(db,user,keyId)
}

async function clearDefault(db,user) {
  await db.execute('UPDATE user_addresses SET is_default=0 WHERE user_id=? AND is_default=1',[user])
}

export function registerAccount(app,pool) {
  const api = express.Router()
  app.use('/api/v1',api)
  const checks = [rateLimit({windowMs:60000,limit:180,message:{error:{code:'rate_limited'}}}),
    (req,res,next)=>{
      if (req.headers['transfer-encoding'] || Number(req.headers['content-length']) > 0) {
        check(req.is('application/json'),415,'json_required')
      }
      check(Object.keys(req.query).length===0 || req.path==='/governorates')
      next()
    },express.json({limit:'8kb',inflate:false})]
  api.get('/governorates',checks,async (req,res)=>{
    check(Object.keys(req.query).every(k => k === 'q'))
    const q = req.query.q === undefined ? '' : text(req.query.q,100)
    const [items] = await pool.execute(`SELECT governorate_id AS id,name_ar AS name FROM governorates
      WHERE is_active=1 AND LOCATE(?,name_ar)>0 ORDER BY name_ar,governorate_id`,[q])
    res.json({items})
  })
  api.get('/governorates/:id/neighborhoods',checks,async (req,res)=>{
    const gov = id(req.params.id)
    const items = await transaction(pool, async db=>{
      await locality(db,gov,null)
      return (await db.execute(`SELECT neighborhood_id AS id,name_ar AS name FROM neighborhoods
        WHERE governorate_id=? AND is_active=1 ORDER BY name_ar,neighborhood_id`,[gov]))[0]
    })
    res.json({items})
  })

  const signedIn = [...checks,authenticate(pool)]
  api.get('/me',signedIn,async (req,res)=>res.json(await getProfile(pool,req.user.user_id)))
  api.get('/me/addresses',signedIn,async (req,res)=>{
    const [rows] = await pool.execute(addressQuery+' ORDER BY is_default DESC,address_id',[req.user.user_id])
    res.json({items:rows.map(address)})
  })

  // Serialize writes by locking the authenticated owner before addresses and reference data.
  const write = (fn,status=200) => async (req,res)=>{
    const user = req.user.user_id
    const result = await transaction(pool,async db=>{
      check(await one(db,`SELECT 1 FROM users WHERE user_id=? AND status='active'
        AND is_phone_verified=1 FOR UPDATE`,[user]),401,'invalid_session')
      return fn(db,user,req)
    })
    if (status===204) return res.sendStatus(204)
    res.status(status).json(result)
  }

  api.patch('/me',signedIn,write(async (db,user,req)=>{
    fields(req.body,['fullName','email','governorateId','neighborhoodId'])
    const data = {...await getProfile(db,user), ...req.body}
    const email = data.email === null ? null : text(data.email,254)
    check(email===null || /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))
    await locality(db,data.governorateId,data.neighborhoodId)
    await db.execute(`UPDATE users SET full_name=?,email=?,governorate_id=?,neighborhood_id=?
      WHERE user_id=?`,[text(data.fullName,160),email,data.governorateId,data.neighborhoodId,user])
    if ('fullName' in req.body) await project(db,user)
    return getProfile(db,user)
  }))
  api.post('/me/addresses',signedIn,write(createAddress,201))
  api.patch('/me/addresses/:id',signedIn,write(async (db,user,req)=>{
    fields(req.body,editable)
    const current = await owned(db,user,req.params.id)
    const data = values({...current,...req.body})
    await locality(db,data[0],data[1])
    await db.execute('UPDATE user_addresses SET '+setAddress+' WHERE user_id=? AND address_id=?',
      [...data,user,current.id])
    return owned(db,user,current.id)
  }))
  api.put('/me/addresses/:id/default',signedIn,write(async (db,user,req)=>{
    check(req.body===undefined || (req.body && !Array.isArray(req.body) && !Object.keys(req.body).length))
    const current = await owned(db,user,req.params.id)
    await locality(db,current.governorateId,current.neighborhoodId)
    await clearDefault(db,user)
    await db.execute('UPDATE user_addresses SET is_default=1 WHERE user_id=? AND address_id=?',[user,current.id])
    return owned(db,user,current.id)
  }))
  api.delete('/me/addresses/:id',signedIn,write(async (db,user,req)=>{
    check(req.body===undefined)
    const current = await owned(db,user,req.params.id)
    try {
      await db.execute('DELETE FROM user_addresses WHERE user_id=? AND address_id=?',[user,current.id])
    } catch (error) {
      if (error.code==='ER_ROW_IS_REFERENCED_2') check(false,409,'address_in_use')
      throw error
    }
  },204))
}

export {fields,id,text,locality}
