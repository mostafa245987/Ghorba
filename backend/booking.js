import express from 'express'
import {rateLimit} from 'express-rate-limit'
import {randomBytes,randomInt,createHmac,createHash,timingSafeEqual} from 'node:crypto'
import {authenticate,allowRoles,check,one,transaction} from './auth.js'
import {fields,id,text} from './account.js'
import {pageOfTwenty} from './pagination.js'

const rows=async(db,sql,args=[])=>(await db.execute(sql,args))[0]
const found=x=>{check(x,404,'not_found');return x}
const sha=v=>createHash('sha256').update(v).digest()
const hashArgs=args=>sha(JSON.stringify(args))
const nonceOf=req=>{
  const key=req.get('Idempotency-Key')
  check(key&&/^[a-zA-Z0-9._:-]{1,128}$/.test(key),400,'invalid_key')
  return key
}
// DECIMAL(8,2) units times DECIMAL(10,2) EGP. Round each line as MySQL does.
function cents(value) {
  const [whole,fraction='']=value.split('.')
  return BigInt(whole+fraction.padEnd(2,'0'))
}
const money=(v,positive=false)=>{
  check(typeof v==='string'&&/^\d{1,8}(\.\d{1,2})?$/.test(v)&&(!positive||(v.split('.')[0].length<=6&&/[1-9]/.test(v))))
  return v
}
function integer(v,min,max){
  check(Number.isInteger(v)&&v>=min&&v<=max)
  return v
}
function offsetOf(q){
  const offset=q.offset??'0'
  check(/^\d{1,4}$/.test(offset)&&+offset<=5000)
  return +offset
}
async function pageOf(db,q,sql,args){
  const offset=offsetOf(q)
  return pageOfTwenty(await rows(db,sql+' LIMIT 21 OFFSET '+offset,args),offset)
}
function iso(v){
  check(typeof v==='string'&&/^[1-9]\d{3}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(v)
    &&!Number.isNaN(Date.parse(v))&&new Date(v).toISOString().slice(0,19)+'Z'===v)
  return v.replace('T',' ').slice(0,19)
}
const utc=v=>v==null?null:String(v)
const daystamp=alias=>`DATE_FORMAT(${alias},'%Y-%m-%dT%H:%i:%sZ')`
const sqlDate=alias=>daystamp(alias)

// Convert trigger rejections into a single retryable conflict code.
async function guarded(fn,code='conflict'){
  try{return await fn()}catch(error){
    if(error.sqlState==='45000'||error.code==='ER_SIGNAL_EXCEPTION'||error.code==='ER_DUP_ENTRY')
      check(false,409,code)
    throw error
  }
}

async function lockBooking(db,user,key){
  const booking=found(await one(db,`SELECT booking_id,booking_code,user_id,provider_id,technician_id,
    provider_service_id,slot_id,payment_method,status,version,note_ar
    FROM service_bookings WHERE booking_id=? FOR UPDATE`,[id(key)]))
  const role=booking.user_id===user?'customer':booking.technician_id===user?'technician':null
  check(role,404,'not_found')
  return {...booking,role}
}

const bookingSelect=`SELECT b.booking_id id,b.booking_code code,b.status,b.version,
  b.provider_id providerId,b.technician_id technicianId,b.user_id customerId,
  b.provider_service_id serviceId,b.address_id addressId,b.address_snapshot address,
  b.service_snapshot service,b.inspection_fee_snapshot inspectionFee,b.issue_tags issueTags,
  b.problem_description problemDescription,b.urgency_type urgency,b.slot_id slotId,b.seat_no seatNo,
  b.payment_method paymentMethod,b.note_ar note,
  ${daystamp('b.created_at')} created,${daystamp('b.completed_at')} completed,
  u.full_name customerName,t.full_name technicianName,
  (SELECT invoice_id FROM invoices i WHERE i.booking_id=b.booking_id) invoiceId
  FROM service_bookings b JOIN users u ON u.user_id=b.user_id
  JOIN users t ON t.user_id=b.technician_id WHERE b.booking_id=?`

async function detail(db,user,key){
  const raw=await one(db,bookingSelect,[id(key)])
  if(!raw)return null
  const role=raw.customerId===user?'customer':raw.technicianId===user?'technician':null
  if(!role)return null
  const {customerId,technicianId,...item}=raw
  item.role=role
  item.history=await rows(db,`SELECT version,from_status fromStatus,to_status toStatus,
    CASE WHEN changed_by_user_id=? THEN 'customer' ELSE 'technician' END actor,
    note_ar note,${daystamp('created_at')} created
    FROM booking_status_history WHERE booking_id=? ORDER BY version`,[customerId,item.id])
  item.unread=Number((await one(db,`SELECT COUNT(*) total FROM booking_messages
    WHERE booking_id=? AND sender_user_id<>? AND is_read=0`,[item.id,user])).total)
  return item
}

async function optionalInvoiceId(db,bookingId){
  return (await one(db,'SELECT invoice_id FROM invoices WHERE booking_id=?',[bookingId]))?.invoice_id??null
}

async function createDraft(db,bookingId){
  const existing=await optionalInvoiceId(db,bookingId)
  if(existing)return existing
  await db.execute(`INSERT INTO invoices(invoice_number,booking_id,user_id,provider_id,
    customer_snapshot,provider_snapshot,service_snapshot,payment_method)
    SELECT ?,booking_id,user_id,provider_id,JSON_OBJECT(),JSON_OBJECT(),JSON_OBJECT(),payment_method
    FROM service_bookings WHERE booking_id=?`,[`GHI-${randomBytes(10).toString('hex')}`,bookingId])
  const invoiceId=(await one(db,'SELECT invoice_id FROM invoices WHERE booking_id=?',[bookingId])).invoice_id
  await db.execute(`INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price)
    SELECT ?,'inspection','رسوم المعاينة',1,inspection_fee_snapshot FROM service_bookings WHERE booking_id=?`,
  [invoiceId,bookingId])
  return invoiceId
}

async function invoiceJson(db,invoiceId){
  const raw=found(await one(db,`SELECT i.invoice_id id,CAST(i.invoice_number AS CHAR) number,i.booking_id bookingId,
    i.provider_id providerId,i.payment_method paymentMethod,i.inspection_amount inspection,
    i.labor_amount labor,i.parts_amount parts,i.platform_fee platformFee,i.discount_amount discount,
    i.total_amount total,${daystamp('i.issued_at')} issued,
    COALESCE(ib.payment_status,'draft') paymentStatus,${daystamp('ib.paid_at')} paidAt
    FROM invoices i LEFT JOIN invoice_balances ib USING(invoice_id)
    WHERE i.invoice_id=?`,[invoiceId]))
  raw.lines=await rows(db,`SELECT line_item_id id,line_type type,description_ar description,
    quantity,unit_price unitPrice,line_total total FROM invoice_line_items WHERE invoice_id=?
    ORDER BY line_item_id`,[invoiceId])
  raw.payments=await rows(db,`SELECT transaction_id id,operation,method,amount,result,
    ${daystamp('created_at')} created FROM payment_transactions WHERE invoice_id=?
    ORDER BY transaction_id`,[invoiceId])
  raw.warranty=await one(db,`SELECT certificate_code code,${daystamp('starts_at')} startsAt,
    ${daystamp('expires_at')} expiresAt,${daystamp('claimed_at')} claimedAt,status
    FROM warranty_state WHERE invoice_id=?`,[invoiceId])??null
  raw.dispute=await one(db,`SELECT dispute_id id,status,reason,resolution,
    ${daystamp('created_at')} created,${daystamp('resolved_at')} resolved
    FROM payment_disputes WHERE invoice_id=?`,[invoiceId])??null
  raw.booking=await one(db,'SELECT booking_id id,booking_code code,status FROM service_bookings WHERE booking_id=?',[raw.bookingId])
  return raw
}

async function ownedInvoice(db,user,key,lock=true){
  const invoice=found(await one(db,`SELECT invoice_id,booking_id,user_id,provider_id,payment_method,
    total_amount,issued_at FROM invoices WHERE invoice_id=? ${lock?'FOR UPDATE':''}`,[id(key)]))
  return invoice
}

async function createBooking(db,user,req){
  const b=req.body
  fields(b,['providerId','serviceId','addressId','issueTags','problemDescription','urgency','slotId','paymentMethod','note'])
  check(b.urgency==='scheduled'||b.urgency==='emergency')
  check(b.paymentMethod==='cash'||b.paymentMethod==='instapay')
  check(Array.isArray(b.issueTags)&&b.issueTags.length<=8)
  const tags=b.issueTags.map(v=>text(v,60))
  const description=text(b.problemDescription,200)
  const note=b.note==null?null:text(b.note,300)
  const providerId=id(b.providerId),serviceId=id(b.serviceId),addressId=id(b.addressId)
  const slotId=b.slotId==null?null:id(b.slotId)
  check(b.urgency==='scheduled'?slotId!==null:slotId===null)
  const nonce=nonceOf(req)
  const args=[providerId,serviceId,addressId,slotId,tags,description,b.urgency,b.paymentMethod,note]
  const hash=hashArgs(args)
  const nonceBuf=Buffer.from(nonce,'ascii')
  const old=await one(db,`SELECT booking_id,request_hash FROM service_bookings
    WHERE user_id=? AND idempotency_key=? FOR UPDATE`,[user,nonceBuf])
  if(old){
    check(old.request_hash.equals(hash),409,'idempotency_conflict')
    return await detail(db,user,old.booking_id)
  }
  const provider=found(await one(db,`SELECT p.provider_id,p.user_id technician_id,p.inspection_fee,
    p.verification_status,u.status user_status,u.role,u.is_phone_verified
    FROM service_providers p JOIN users u ON u.user_id=p.user_id WHERE p.provider_id=? FOR SHARE`,[providerId]))
  check(provider.verification_status==='approved'&&provider.user_status==='active'
    &&provider.role==='provider'&&Number(provider.is_phone_verified)===1,409,'provider_unavailable')
  check(provider.technician_id!==user,403,'forbidden')
  const service=found(await one(db,`SELECT provider_service_id,service_name_ar,indicative_price
    FROM provider_services WHERE provider_service_id=? AND provider_id=? AND is_active=1 FOR SHARE`,[serviceId,providerId]))
  const address=found(await one(db,`SELECT address_id,label,street_details,building,floor_no,apartment,
    landmark_notes,governorate_id,neighborhood_id FROM user_addresses WHERE address_id=? AND user_id=? FOR SHARE`,[addressId,user]))
  let seat=null
  if(slotId){
    const slot=found(await one(db,`SELECT slot_id,capacity,status,starts_at>NOW(6) future
      FROM provider_slots WHERE slot_id=? AND provider_id=? FOR UPDATE`,[slotId,providerId]))
    check(slot.status==='open'&&Number(slot.future)===1,409,'slot_unavailable')
    const stale=await rows(db,`SELECT b.booking_id FROM service_bookings b
      JOIN slot_reservations r ON r.booking_id=b.booking_id
      WHERE r.slot_id=? AND r.status='held' AND r.expires_at<=NOW(6) AND b.status='pending'
      FOR UPDATE`,[slotId])
    for(const row of stale)await guarded(()=>db.execute(`UPDATE service_bookings SET status='cancelled',
      changed_by_user_id=user_id,note_ar='انتهاء مهلة الحجز' WHERE booking_id=?`,[row.booking_id]))
    const used=(await rows(db,`SELECT live_seat FROM slot_reservations
      WHERE slot_id=? AND live_seat IS NOT NULL FOR UPDATE`,[slotId])).map(r=>Number(r.live_seat))
    for(let n=1;n<=Number(slot.capacity);n++)if(!used.includes(n)){seat=n;break}
    check(seat!==null,409,'slot_full')
  }
  const code='GH-'+randomBytes(5).toString('hex').toUpperCase()
  const addressSnapshot=JSON.stringify({label:address.label,streetDetails:address.street_details,
    building:address.building,floor:address.floor_no,apartment:address.apartment,
    landmarkNotes:address.landmark_notes,governorateId:String(address.governorate_id),
    neighborhoodId:String(address.neighborhood_id)})
  const serviceSnapshot=JSON.stringify({id:String(service.provider_service_id),
    name:service.service_name_ar,price:String(service.indicative_price)})
  await guarded(()=>db.execute(`INSERT INTO service_bookings(booking_code,user_id,provider_id,technician_id,
    provider_service_id,address_id,idempotency_key,request_hash,address_snapshot,service_snapshot,
    inspection_fee_snapshot,issue_tags,problem_description,urgency_type,slot_id,seat_no,payment_method,
    note_ar,changed_by_user_id) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
  [code,user,providerId,provider.technician_id,serviceId,addressId,nonceBuf,hash,addressSnapshot,
    serviceSnapshot,provider.inspection_fee,JSON.stringify(tags),description,b.urgency,slotId,seat,
    b.paymentMethod,note,user]))
  const created=await one(db,'SELECT booking_id FROM service_bookings WHERE user_id=? AND idempotency_key=?',[user,nonceBuf])
  return detail(db,user,created.booking_id)
}

async function changeStatus(db,user,key,b){
  fields(b,['status','note'])
  const note=b.note==null?null:text(b.note,300)
  const booking=await lockBooking(db,user,key)
  const current=booking.status
  const target=b.status
  const cancel=['pending','confirmed','en_route'].includes(current)&&target==='cancelled'
  const allowed=booking.role==='technician'
    ?(cancel||['pending:confirmed','confirmed:en_route','inspecting:in_progress','in_progress:completed']
      .includes(current+':'+target))
    :cancel
  if(!allowed&&booking.role==='customer'&&target!=='cancelled')check(false,403,'forbidden')
  check(allowed,409,'invalid_transition')
  if(target==='confirmed'&&booking.slot_id){
    const reservation=found(await one(db,`SELECT status,expires_at>NOW(6) live FROM slot_reservations
      WHERE booking_id=? FOR UPDATE`,[booking.booking_id]))
    check(reservation.status==='held'&&Number(reservation.live)===1,409,'hold_expired')
  }
  await guarded(()=>db.execute(`UPDATE service_bookings SET status=?,changed_by_user_id=?,note_ar=?
    WHERE booking_id=?`,[target,user,note,booking.booking_id]))
  if(target==='completed')await createDraft(db,booking.booking_id)
  return detail(db,user,booking.booking_id)
}

function arrivalDigest(secret,id,pin) {
  return createHmac('sha256',secret).update('ghorba:arrival:v2:'+id+':'+pin).digest()
}
async function arrivalPin(db,user,key,secret){
  const booking=await lockBooking(db,user,key)
  check(booking.role==='customer',403,'forbidden')
  check(booking.status==='en_route',409,'invalid_state')
  await db.execute(`UPDATE booking_pins SET invalidated_at=NOW(6)
    WHERE booking_id=? AND open_guard=1`,[booking.booking_id])
  const pin=String(randomInt(1000000)).padStart(6,'0')
  const hash=arrivalDigest(secret,booking.booking_id,pin)
  await guarded(()=>db.execute(`INSERT INTO booking_pins(booking_id,purpose,verification_pin_hash,
    key_version,expires_at) VALUES(?,'arrival',?,2,NOW(6)+INTERVAL 10 MINUTE)`,[booking.booking_id,hash]))
  const row=await one(db,`SELECT ${daystamp('expires_at')} expiresAt FROM booking_pins
    WHERE booking_id=? AND open_guard=1`,[booking.booking_id])
  return {pin,expiresAt:row.expiresAt}
}

async function verifyPin(db,user,key,b,secret){
  fields(b,['pin'])
  check(typeof b.pin==='string'&&/^\d{6}$/.test(b.pin))
  const booking=await lockBooking(db,user,key)
  check(booking.role==='technician',403,'forbidden')
  check(booking.status==='en_route',409,'invalid_state')
  const pin=found(await one(db,`SELECT pin_id,key_version,verification_pin_hash,attempts,expires_at>NOW(6) live
    FROM booking_pins WHERE booking_id=? AND purpose='arrival' AND open_guard=1 FOR UPDATE`,[booking.booking_id]))
  check(Number(pin.live)===1,409,'pin_expired')
  check(Number(pin.attempts)<5,429,'pin_locked')
  // Only pre-upgrade challenges may finish their original short lifetime.
  check([1,2].includes(Number(pin.key_version)),409,'pin_reissue_required')
  const hash=Number(pin.key_version)===1
    ?sha(`${booking.booking_id}:${b.pin}`):arrivalDigest(secret,booking.booking_id,b.pin)
  if(!timingSafeEqual(pin.verification_pin_hash,hash)){
    await db.execute('UPDATE booking_pins SET attempts=attempts+1 WHERE pin_id=?',[pin.pin_id])
    return {verified:false,remaining:4-Number(pin.attempts)}
  }
  await db.execute('UPDATE booking_pins SET consumed_at=NOW(6) WHERE pin_id=?',[pin.pin_id])
  await guarded(()=>db.execute(`UPDATE service_bookings SET status='inspecting',
    changed_by_user_id=? WHERE booking_id=?`,[user,booking.booking_id]))
  return detail(db,user,booking.booking_id)
}

async function listBookings(db,user,q,asProvider){
  const roleCheck=asProvider?'b.technician_id=?':'b.user_id=?'
  check(q.role===undefined||['customer','provider'].includes(q.role))
  const provider=q.role==='provider'
  const data=await pageOf(db,q,`SELECT b.booking_id id,b.booking_code code,b.status,b.urgency_type urgency,
    b.problem_description problemDescription,b.inspection_fee_snapshot inspectionFee,
    ${daystamp('b.created_at')} created,${daystamp('b.completed_at')} completed,
    u.full_name customerName,t.full_name technicianName,
    (SELECT invoice_id FROM invoices i WHERE i.booking_id=b.booking_id) invoiceId
    FROM service_bookings b JOIN users u ON u.user_id=b.user_id JOIN users t ON t.user_id=b.technician_id
    WHERE ${provider?'b.technician_id=?':'b.user_id=?'} ORDER BY b.created_at DESC,b.booking_id DESC`,
  [user])
  return data
}

async function messages(db,user,key,q){
  const booking=await lockBookingRead(db,user,key)
  const data=await pageOf(db,q,`SELECT message_id id,
    CASE WHEN sender_user_id=customer_id THEN 'customer' ELSE 'technician' END sender,
    body_text body,is_read isRead,${daystamp('created_at')} created
    FROM booking_messages WHERE booking_id=? ORDER BY created_at,message_id`,[booking.booking_id])
  for(const m of data.items)m.isRead=Boolean(Number(m.isRead))
  return data
}
async function lockBookingRead(db,user,key){
  const booking=found(await one(db,`SELECT booking_id,user_id,technician_id,status
    FROM service_bookings WHERE booking_id=?`,[id(key)]))
  check(booking.user_id===user||booking.technician_id===user,404,'not_found')
  return booking
}
async function sendMessage(db,user,key,b){
  fields(b,['body'])
  const bodyText=text(b.body,1000)
  const booking=await lockBooking(db,user,key)
  check(!['cancelled','completed'].includes(booking.status),409,'closed')
  await db.execute(`INSERT INTO booking_messages(booking_id,customer_id,technician_id,sender_user_id,body_text)
    VALUES(?,?,?,?,?)`,[booking.booking_id,booking.user_id,booking.technician_id,user,bodyText])
  return messages(db,user,key,{offset:'0'})
}
async function readMessages(db,user,key,body){
  check(body===undefined||(body&&typeof body==='object'&&!Array.isArray(body)&&!Object.keys(body).length))
  const booking=await lockBooking(db,user,key)
  const [info]=await db.execute(`UPDATE booking_messages SET is_read=1
    WHERE booking_id=? AND sender_user_id<>? AND is_read=0`,[booking.booking_id,user])
  return {updated:info.affectedRows}
}

async function tracking(db,user,key){
  const booking=await lockBookingRead(db,user,key)
  const row=await one(db,`SELECT ROUND(ST_Latitude(technician_location),7) lat,
    ROUND(ST_Longitude(technician_location),7) lon,eta_minutes etaMinutes,
    ${daystamp('updated_at')} updated FROM booking_tracking WHERE booking_id=?`,[booking.booking_id])
  return {tracking:row??null}
}
function coord(v,min,max){
  check(typeof v==='number'&&Number.isFinite(v)&&v>=min&&v<=max)
  return v
}
async function setTracking(db,user,key,b){
  fields(b,['lat','lon','etaMinutes'])
  const lat=coord(b.lat,-90,90),lon=coord(b.lon,-180,180)
  const eta=integer(b.etaMinutes,0,600)
  const booking=await lockBooking(db,user,key)
  check(booking.role==='technician',403,'forbidden')
  check(booking.status==='en_route',409,'invalid_state')
  await guarded(()=>db.execute(`INSERT INTO booking_tracking(booking_id,technician_location,eta_minutes)
    VALUES(?,ST_GeomFromText(?,4326),?) ON DUPLICATE KEY UPDATE
    technician_location=VALUES(technician_location),eta_minutes=VALUES(eta_minutes)`,
  [booking.booking_id,`POINT(${lat} ${lon})`,eta]))
  return tracking(db,user,key)
}

async function invoiceOfBooking(db,user,key){
  const booking=await lockBookingRead(db,user,key)
  const id=found(await optionalInvoiceId(db,booking.booking_id))
  return invoiceJson(db,id)
}

async function draftLines(db,user,key,b){
  fields(b,['lines'])
  check(Array.isArray(b.lines)&&b.lines.length<=10)
  let subtotal=0n
  const lines=b.lines.map(line=>{
    fields(line,['type','description','quantity','unitPrice'])
    check(['labor','parts','platform_fee'].includes(line.type))
    const description=text(line.description,250)
    const quantity=money(line.quantity,true)
    const unitPrice=money(line.unitPrice)
    subtotal+=(cents(quantity)*cents(unitPrice)+50n)/100n
    check(subtotal<=9999999999n,400,'invoice_overflow')
    return [line.type,description,quantity,unitPrice]
  })
  const booking=await lockBooking(db,user,key)
  check(booking.role==='technician',403,'forbidden')
  const invoiceId=found(await optionalInvoiceId(db,booking.booking_id))
  const invoice=found(await one(db,`SELECT issued_at FROM invoices WHERE invoice_id=? FOR UPDATE`,[invoiceId]))
  check(invoice.issued_at===null,409,'invoice_issued')
  const inspection=await one(db,`SELECT COALESCE(SUM(line_total),0) amount FROM invoice_line_items
    WHERE invoice_id=? AND line_type='inspection'`,[invoiceId])
  check(subtotal+cents(String(inspection.amount))<=9999999999n,400,'invoice_overflow')
  await db.execute(`DELETE FROM invoice_line_items WHERE invoice_id=? AND line_type<>'inspection'`,[invoiceId])
  for(const [type,description,quantity,unitPrice] of lines)
    await db.execute(`INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price)
      VALUES(?,?,?,?,?)`,[invoiceId,type,description,quantity,unitPrice])
  return invoiceJson(db,invoiceId)
}

async function issueInvoice(db,user,key){
  const booking=await lockBooking(db,user,key)
  check(booking.role==='technician',403,'forbidden')
  const invoiceId=found(await optionalInvoiceId(db,booking.booking_id))
  const invoice=found(await one(db,`SELECT issued_at FROM invoices WHERE invoice_id=? FOR UPDATE`,[invoiceId]))
  check(invoice.issued_at===null,409,'already_issued')
  await guarded(()=>db.execute('UPDATE invoices SET issued_at=NOW(6) WHERE invoice_id=?',[invoiceId]))
  return invoiceJson(db,invoiceId)
}

async function paymentProjection(db,transactionId){
  return one(db,`SELECT transaction_id id,operation,method,amount,result,${daystamp('created_at')} created
    FROM payment_transactions WHERE transaction_id=?`,[transactionId])
}

async function payInvoice(db,user,key,b){
  const invoiceId=id(key)
  check(b===undefined||(b&&typeof b==='object'&&!Array.isArray(b)&&Object.keys(b).every(k=>k==='simulate')))
  const simulate=b?.simulate??'succeeded'
  check(['succeeded','declined'].includes(simulate))
  const nonce=nonceOf({get:name=>name==='Idempotency-Key'?db.__nonce:undefined})
  // The caller stores the request header on db to avoid a second lookup.
  const invoice=await ownedInvoice(db,user,invoiceId)
  check(invoice.user_id===user,404,'not_found')
  check(invoice.issued_at!==null,409,'not_issued')
  const due=String(invoice.total_amount)
  const operation=/^0(\.0+)?$/.test(due)?'zero_settlement':'settle'
  const method=operation==='zero_settlement'?'none':invoice.payment_method
  const hash=hashArgs([invoice.invoice_id,operation,method,due,simulate])
  const nonceBuf=Buffer.from(nonce,'ascii')
  const old=await one(db,`SELECT request_hash,invoice_id,amount,method,original_transaction_id,transaction_id
    FROM payment_transactions WHERE actor_user_id=? AND operation=? AND idempotency_key=? FOR SHARE`,
  [user,operation,nonceBuf])
  if(old){
    check(old.request_hash.equals(hash)&&String(old.invoice_id)===String(invoice.invoice_id)
      &&String(old.amount)===due,409,'idempotency_conflict')
    return {payment:await paymentProjection(db,old.transaction_id),invoice:await invoiceJson(db,invoice.invoice_id)}
  }
  const existing=await one(db,`SELECT transaction_id FROM payment_transactions
    WHERE invoice_id=? AND effective_kind=1 FOR SHARE`,[invoice.invoice_id])
  check(!existing,409,'already_paid')
  const reference=`SIM-${randomBytes(12).toString('hex')}`
  await guarded(()=>db.execute(`INSERT INTO payment_transactions(invoice_id,actor_user_id,operation,
    method,amount,idempotency_key,request_hash,simulation_reference,result)
    VALUES(?,?,?,?,?,?,?,?,?)`,
  [invoice.invoice_id,user,operation,method,due,nonceBuf,hash,reference,simulate]))
  const tx=await one(db,`SELECT transaction_id FROM payment_transactions
    WHERE actor_user_id=? AND operation=? AND idempotency_key=?`,[user,operation,nonceBuf])
  return {payment:await paymentProjection(db,tx.transaction_id),invoice:await invoiceJson(db,invoice.invoice_id)}
}

async function refundInvoice(db,user,key,b){
  const invoiceId=id(key)
  check(b===undefined||(b&&typeof b==='object'&&!Array.isArray(b)&&!Object.keys(b).length))
  const nonce=nonceOf({get:name=>name==='Idempotency-Key'?db.__nonce:undefined})
  const invoice=found(await one(db,`SELECT invoice_id,total_amount,payment_method,issued_at
    FROM invoices WHERE invoice_id=? FOR UPDATE`,[invoiceId]))
  check(invoice.issued_at!==null,409,'not_issued')
  const paid=found(await one(db,`SELECT transaction_id,amount FROM payment_transactions
    WHERE invoice_id=? AND effective_kind=1 AND operation='settle' FOR SHARE`,[invoiceId]))
  const nonceBuf=Buffer.from(nonce,'ascii')
  const hash=hashArgs([invoice.invoice_id,'refund',String(invoice.total_amount),String(paid.transaction_id)])
  const old=await one(db,`SELECT request_hash,invoice_id,original_transaction_id,transaction_id
    FROM payment_transactions WHERE actor_user_id=? AND operation='refund' AND idempotency_key=? FOR SHARE`,
  [user,nonceBuf])
  if(old){
    check(old.request_hash.equals(hash)&&String(old.invoice_id)===String(invoice.invoice_id)
      &&String(old.original_transaction_id)===String(paid.transaction_id),409,'idempotency_conflict')
    return {payment:await paymentProjection(db,old.transaction_id),invoice:await invoiceJson(db,invoice.invoice_id)}
  }
  const existingRefund=await one(db,`SELECT transaction_id FROM payment_transactions
    WHERE invoice_id=? AND effective_kind=2 FOR SHARE`,[invoiceId])
  check(!existingRefund,409,'already_refunded')
  const dispute=await one(db,`SELECT 1 ok FROM payment_disputes WHERE invoice_id=? AND status='open' FOR SHARE`,[invoiceId])
  check(!dispute,409,'disputed')
  const reference=`REF-${randomBytes(12).toString('hex')}`
  await guarded(()=>db.execute(`INSERT INTO payment_transactions(invoice_id,actor_user_id,operation,
    method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result)
    VALUES(?,?,'refund',?,?,?,?,?,?,'succeeded')`,
  [invoiceId,user,invoice.payment_method,invoice.total_amount,paid.transaction_id,nonceBuf,hash,reference]))
  const tx=await one(db,`SELECT transaction_id FROM payment_transactions
    WHERE actor_user_id=? AND operation='refund' AND idempotency_key=?`,[user,nonceBuf])
  return {payment:await paymentProjection(db,tx.transaction_id),invoice:await invoiceJson(db,invoiceId)}
}

async function openDispute(db,user,key,b){
  fields(b,['reason'])
  const reason=text(b.reason,500)
  const invoice=found(await one(db,`SELECT invoice_id,user_id FROM invoices WHERE invoice_id=? FOR UPDATE`,[id(key)]))
  check(invoice.user_id===user,404,'not_found')
  const existing=await one(db,'SELECT dispute_id FROM payment_disputes WHERE invoice_id=?',[invoice.invoice_id])
  check(!existing,409,'dispute_exists')
  await guarded(()=>db.execute(`INSERT INTO payment_disputes(invoice_id,opened_by_user_id,reason)
    VALUES(?,?,?)`,[invoice.invoice_id,user,reason]))
  const row=await one(db,`SELECT dispute_id id,status,reason,${daystamp('created_at')} created
    FROM payment_disputes WHERE invoice_id=?`,[invoice.invoice_id])
  return {dispute:row,invoice:await invoiceJson(db,invoice.invoice_id)}
}

async function resolveDispute(db,user,key,b){
  fields(b,['status','resolution'])
  check(['resolved','dismissed'].includes(b.status))
  const resolution=text(b.resolution,500)
  const old=found(await one(db,`SELECT dispute_id,invoice_id,status FROM payment_disputes
    WHERE dispute_id=? FOR UPDATE`,[id(key)]))
  check(old.status==='open',409,'already_closed')
  await guarded(()=>db.execute(`UPDATE payment_disputes SET status=?,resolved_by_admin_id=?,resolution=?
    WHERE dispute_id=?`,[b.status,user,resolution,old.dispute_id]))
  return {dispute:await one(db,`SELECT dispute_id id,status,reason,resolution,
    ${daystamp('created_at')} created,${daystamp('resolved_at')} resolved
    FROM payment_disputes WHERE dispute_id=?`,[old.dispute_id]),
  invoice:await invoiceJson(db,old.invoice_id)}
}

async function claimWarranty(db,user,key,b){
  check(b===undefined||(b&&typeof b==='object'&&!Array.isArray(b)&&!Object.keys(b).length))
  const invoice=found(await one(db,`SELECT invoice_id,user_id FROM invoices WHERE invoice_id=? FOR UPDATE`,[id(key)]))
  check(invoice.user_id===user,404,'not_found')
  const warranty=found(await one(db,`SELECT invoice_id,claimed_at FROM warranties
    WHERE invoice_id=? FOR UPDATE`,[invoice.invoice_id]))
  check(warranty.claimed_at===null,409,'already_claimed')
  await guarded(()=>db.execute('UPDATE warranties SET claimed_at=NOW(6) WHERE invoice_id=?',[invoice.invoice_id]))
  return {invoice:await invoiceJson(db,invoice.invoice_id)}
}

// Never publish a contact number or email from either free-text field.
const contact=value=>typeof value==='string' &&
  /[^\s@]+\s*@\s*[^\s@]+\.[^\s@]+|(?:\p{Nd}[\p{P}\p{Z}\p{Cf}+()\s]*){7}/u.test(value.normalize('NFKC'))
async function createReview(db,user,key,b){
  fields(b,['rating','comment','tags'])
  integer(b.rating,1,5)
  const tags=b.tags==null?[]:b.tags
  check(Array.isArray(tags)&&tags.length<=8)
  const cleanTags=tags.map(v=>text(v,60))
  const comment=b.comment==null?null:text(b.comment,1000)
  check(!contact(comment)&&!cleanTags.some(contact),400,'private_contact')
  const booking=await lockBooking(db,user,key)
  check(booking.role==='customer',403,'forbidden')
  check(booking.status==='completed',409,'not_completed')
  const existing=await one(db,'SELECT review_id FROM provider_reviews WHERE booking_id=?',[booking.booking_id])
  check(!existing,409,'already_reviewed')
  await guarded(()=>db.execute(`INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags,comment_ar)
    VALUES(?,?,?,?,?,?)`,[booking.booking_id,user,booking.provider_id,b.rating,JSON.stringify(cleanTags),comment]))
  const row=await one(db,'SELECT review_id id FROM provider_reviews WHERE booking_id=?',[booking.booking_id])
  return {id:row.id,rating:b.rating}
}

async function providerReviews(db,key,q){
  const provider=found(await one(db,`SELECT p.provider_id FROM service_providers p
    JOIN users u ON u.user_id=p.user_id WHERE p.provider_id=? AND p.verification_status='approved'
    AND u.status='active' AND u.is_phone_verified=1`,[id(key)]))
  const page=await pageOf(db,q,`SELECT review_id id,rating,review_tags tags,comment_ar comment,
    ${daystamp('created_at')} created FROM provider_reviews WHERE provider_id=?
    ORDER BY created_at DESC,review_id DESC`,[provider.provider_id])
  for(const row of page.items){
    if(contact(row.comment))row.comment=null
    row.tags=Array.isArray(row.tags)?row.tags.filter(tag=>typeof tag==='string'&&!contact(tag)):[]
  }
  return page
}

async function providerSlots(db,key){
  const provider=found(await one(db,`SELECT p.provider_id FROM service_providers p
    JOIN users u ON u.user_id=p.user_id WHERE p.provider_id=? AND p.verification_status='approved'
    AND u.status='active' AND u.is_phone_verified=1`,[id(key)]))
  const items=await rows(db,`SELECT s.slot_id id,${daystamp('s.starts_at')} startsAt,
    ${daystamp('s.ends_at')} endsAt,s.capacity,s.status,
    (SELECT COUNT(*) FROM slot_reservations r WHERE r.slot_id=s.slot_id AND r.live_seat IS NOT NULL
      AND (r.status<>'held' OR r.expires_at>NOW(6))) reserved
    FROM provider_slots s WHERE s.provider_id=? AND s.status='open' AND s.starts_at>NOW(6)
    ORDER BY s.starts_at LIMIT 50`,[provider.provider_id])
  for(const s of items){
    s.reserved=Number(s.reserved)
    s.available=Math.max(0,Number(s.capacity)-s.reserved)
  }
  return {items}
}

async function mySlots(db,user,q){
  const profile=found(await one(db,'SELECT provider_id FROM service_providers WHERE user_id=?',[user]))
  return pageOf(db,q,`SELECT s.slot_id id,${daystamp('s.starts_at')} startsAt,
    ${daystamp('s.ends_at')} endsAt,s.capacity,s.status,
    (SELECT COUNT(*) FROM slot_reservations r WHERE r.slot_id=s.slot_id AND r.live_seat IS NOT NULL
      AND (r.status<>'held' OR r.expires_at>NOW(6))) reserved
    FROM provider_slots s WHERE s.provider_id=? ORDER BY s.starts_at DESC,s.slot_id DESC`,[profile.provider_id])
}

async function newSlot(db,user,b){
  fields(b,['startsAt','endsAt','capacity'])
  const startsAt=iso(b.startsAt),endsAt=iso(b.endsAt)
  check(startsAt<endsAt&&Date.parse(b.startsAt)>Date.now(),409,'slot_unavailable')
  integer(b.capacity,1,50)
  const profile=found(await one(db,'SELECT provider_id FROM service_providers WHERE user_id=?',[user]))
  await guarded(()=>db.execute(`INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity)
    VALUES(?,?,?,?)`,[profile.provider_id,startsAt,endsAt,b.capacity]),'slot_conflict')
  const row=await one(db,`SELECT slot_id id,${daystamp('starts_at')} startsAt,${daystamp('ends_at')} endsAt,
    capacity,status FROM provider_slots WHERE provider_id=? AND starts_at=? AND ends_at=?`,
  [profile.provider_id,startsAt,endsAt])
  return row
}

async function setSlotStatus(db,user,key,b){
  fields(b,['status'])
  check(['open','closed'].includes(b.status))
  const slot=found(await one(db,`SELECT s.slot_id FROM provider_slots s
    JOIN service_providers p ON p.provider_id=s.provider_id
    WHERE s.slot_id=? AND p.user_id=? FOR UPDATE`,[id(key),user]))
  await db.execute('UPDATE provider_slots SET status=? WHERE slot_id=?',[b.status,slot.slot_id])
  return {id:slot.slot_id,status:b.status}
}

async function adminInvoices(db,q){
  const offset=offsetOf(q)
  check(q.status===undefined||['unpaid','paid','disputed','refunded'].includes(q.status))
  const args=[]
  let filter='i.issued_at IS NOT NULL'
  if(q.status){filter+=' AND ib.payment_status=?';args.push(q.status)}
  const items=await rows(db,`SELECT i.invoice_id id,CAST(i.invoice_number AS CHAR) number,i.booking_id bookingId,
    i.total_amount total,ib.payment_status paymentStatus,${daystamp('i.issued_at')} issued,
    u.full_name customerName,t.full_name providerName
    FROM invoices i JOIN invoice_balances ib ON ib.invoice_id=i.invoice_id
    JOIN users u ON u.user_id=i.user_id JOIN service_providers p ON p.provider_id=i.provider_id
    JOIN users t ON t.user_id=p.user_id WHERE ${filter}
    ORDER BY i.invoice_id DESC LIMIT 21 OFFSET ${offset}`,args)
  return pageOfTwenty(items,offset)
}

async function adminDisputes(db,q){
  const offset=offsetOf(q)
  check(q.status===undefined||['open','resolved','dismissed'].includes(q.status))
  const args=[]
  let filter='1'
  if(q.status){filter='d.status=?';args.push(q.status)}
  const items=await rows(db,`SELECT d.dispute_id id,d.invoice_id invoiceId,d.status,d.reason,
    d.resolution,${daystamp('d.created_at')} created,${daystamp('d.resolved_at')} resolved,
    i.total_amount total,u.full_name customerName
    FROM payment_disputes d JOIN invoices i ON i.invoice_id=d.invoice_id
    JOIN users u ON u.user_id=d.opened_by_user_id WHERE ${filter}
    ORDER BY d.dispute_id DESC LIMIT 21 OFFSET ${offset}`,args)
  return pageOfTwenty(items,offset)
}

export function registerBooking(app,pool,secret){
  if(!Buffer.isBuffer(secret)||secret.length!==32)throw Error('Missing arrival signing key')
  const api=express.Router()
  app.use('/api/v1/booking',api)
  api.use(rateLimit({windowMs:60000,limit:180,message:{error:{code:'rate_limited'}}}),
    authenticate(pool),express.json({limit:'32kb',inflate:false}))
  function route(method,path,keys,fn,roles){
    api[method](path,roles?allowRoles(...roles):(req,res,next)=>next(),async(req,res)=>{
      check(Object.keys(req.query).every(k=>keys.includes(k)&&typeof req.query[k]==='string'))
      const user=req.user.user_id
      res.json(await transaction(pool,async db=>{
        if(method!=='get'){
          check(await one(db,`SELECT 1 FROM users WHERE user_id=? AND role=? AND status='active'
            AND is_phone_verified=1 FOR UPDATE`,[user,req.user.role]),401,'invalid_session')
          db.__nonce=req.get('Idempotency-Key')
        }
        return fn(db,user,req)
      }))
    })
  }
  const any=undefined
  route('get','/bookings',['role','offset'],(db,user,req)=>listBookings(db,user,req.query,false),any)
  route('post','/bookings',[],(db,user,req)=>createBooking(db,user,req),['user'])
  route('get','/bookings/:id',[],(db,user,req)=>detail(db,user,req.params.id).then(found),any)
  route('put','/bookings/:id/status',[],(db,user,req)=>changeStatus(db,user,req.params.id,req.body),any)
  route('post','/bookings/:id/arrival-pin',[],(db,user,req)=>arrivalPin(db,user,req.params.id,secret),['user'])
  route('post','/bookings/:id/pin',[],(db,user,req)=>verifyPin(db,user,req.params.id,req.body,secret),['provider'])
  route('get','/bookings/:id/messages',['offset'],(db,user,req)=>messages(db,user,req.params.id,req.query),any)
  route('post','/bookings/:id/messages',[],(db,user,req)=>sendMessage(db,user,req.params.id,req.body),any)
  route('put','/bookings/:id/messages/read',[],(db,user,req)=>readMessages(db,user,req.params.id,req.body),any)
  route('get','/bookings/:id/tracking',[],(db,user,req)=>tracking(db,user,req.params.id),any)
  route('put','/bookings/:id/tracking',[],(db,user,req)=>setTracking(db,user,req.params.id,req.body),['provider'])
  route('get','/bookings/:id/invoice',[],(db,user,req)=>invoiceOfBooking(db,user,req.params.id),any)
  route('put','/bookings/:id/invoice/lines',[],(db,user,req)=>draftLines(db,user,req.params.id,req.body),['provider'])
  route('post','/bookings/:id/invoice/issue',[],(db,user,req)=>issueInvoice(db,user,req.params.id),['provider'])
  route('post','/bookings/:id/review',[],(db,user,req)=>createReview(db,user,req.params.id,req.body),['user'])
  route('post','/invoices/:id/pay',[],(db,user,req)=>payInvoice(db,user,req.params.id,req.body),['user'])
  route('post','/invoices/:id/refund',[],(db,user,req)=>refundInvoice(db,user,req.params.id,req.body),['admin'])
  route('post','/invoices/:id/disputes',[],(db,user,req)=>openDispute(db,user,req.params.id,req.body),['user'])
  route('post','/invoices/:id/warranty/claim',[],(db,user,req)=>claimWarranty(db,user,req.params.id,req.body),['user'])
  route('get','/slots/mine',['offset'],(db,user,req)=>mySlots(db,user,req.query),['provider'])
  route('post','/slots',[],(db,user,req)=>newSlot(db,user,req.body),['provider'])
  route('put','/slots/:id',[],(db,user,req)=>setSlotStatus(db,user,req.params.id,req.body),['provider'])
  route('get','/providers/:id/reviews',['offset'],(db,user,req)=>providerReviews(db,req.params.id,req.query),any)
  route('get','/providers/:id/slots',[],(db,user,req)=>providerSlots(db,req.params.id),any)
  route('get','/admin/invoices',['status','offset'],(db,user,req)=>adminInvoices(db,req.query),['admin'])
  route('get','/admin/disputes',['status','offset'],(db,user,req)=>adminDisputes(db,req.query),['admin'])
  route('put','/admin/disputes/:id',[],(db,user,req)=>resolveDispute(db,user,req.params.id,req.body),['admin'])
}
