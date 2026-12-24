import {createHash} from 'node:crypto'
import {check,one} from './auth.js'

// The caller holds the actor row lock. A replay returns the original reference only.
export async function create(db,user,req,operation,args,sql,scope=false){
  const nonce=req.get('Idempotency-Key')
  check(nonce&&/^[a-zA-Z0-9._:-]{1,128}$/.test(nonce))
  const key=scope?createHash('sha256').update(JSON.stringify([user,operation,nonce])).digest('hex'):nonce
  const hash=createHash('sha256').update(JSON.stringify(args)).digest()
  const old=await one(db,`SELECT request_hash,response_reference FROM idempotency_requests
    WHERE actor_user_id=? AND operation=? AND idempotency_key=? FOR UPDATE`,[user,operation,key])
  if(old){
    check(old.request_hash.equals(hash),409,'idempotency_conflict')
    return {id:old.response_reference}
  }
  await db.execute(sql,[...args,user])
  const {ref}=await one(db,'SELECT CAST(LAST_INSERT_ID() AS CHAR) ref')
  await db.execute(`INSERT INTO idempotency_requests(actor_user_id,operation,idempotency_key,request_hash,
    outcome,response_status,response_reference) VALUES(?,?,?,?,'succeeded',200,?)`,[user,operation,key,hash,ref])
  return {id:ref}
}
