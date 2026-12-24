import assert from 'node:assert/strict'
import {createHash,randomBytes} from 'node:crypto'
import {seedBooking} from './bookingFixtures.js'

export async function bookingTests(t,pool,base,request,call,{user,admin},peer){
  await seedBooking(pool)
  // The test server shares the OTP IP limit, so create this disposable session directly.
  const providerUser=(await pool.query("SELECT user_id FROM users WHERE phone_number='+201000000026'"))[0][0].user_id
  const providerToken=randomBytes(32).toString('hex')
  await pool.execute(`INSERT INTO auth_sessions(session_id,user_id,access_token_hash,access_expires_at,expires_at)
    VALUES (?,?,?,UTC_TIMESTAMP(6)+INTERVAL 15 MINUTE,UTC_TIMESTAMP(6)+INTERVAL 1 DAY)`,
  [randomBytes(16),providerUser,createHash('sha256').update(providerToken).digest()])
  const provider=providerToken
  async function raw(token,path,body,method,key){
    const headers={Authorization:'Bearer '+token,'Content-Type':'application/json'}
    if(key)headers['Idempotency-Key']=key
    const r=await fetch(base+'/api/v1/booking'+path,{
      method:method??(body===undefined?'GET':'POST'),
      headers,body:body===undefined?undefined:JSON.stringify(body)})
    return {status:r.status,data:await r.json()}
  }
  async function api(path,body,status=200,{token=user,method,key}={}){
    const r=await raw(token,path,body,method,key)
    assert.equal(r.status,status,path+' '+JSON.stringify(r.data.error))
    return r.data
  }
  const ids=await pool.query(`SELECT p.provider_id,p.user_id technician_id,
    (SELECT provider_service_id FROM provider_services WHERE provider_id=p.provider_id AND is_active=1) service_id
    FROM service_providers p JOIN users u ON u.user_id=p.user_id WHERE u.phone_number='+201000000026'`)
  const {provider_id:providerId,technician_id:technicianId,service_id:serviceId}=ids[0][0]
  const addressId=async phone=>{
    const [rows]=await pool.query(`SELECT a.address_id id FROM user_addresses a JOIN users u USING(user_id)
      WHERE u.phone_number=? ORDER BY a.address_id DESC LIMIT 1`,[phone])
    return String(rows[0].id)
  }
  const userAddress=await addressId('+201000000023'),peerAddress=await addressId('+201000000025')
  const future=hours=>new Date(Date.now()+hours*3600000).toISOString().slice(0,19)+'Z'
  const slotBody=(startHours,capacity=1)=>({startsAt:future(startHours),endsAt:future(startHours+1),capacity})
  async function newSlot(body=slotBody(48),token=provider,status=200){
    const r=await raw(token,'/slots',body,'POST')
    assert.equal(r.status,status,'create slot '+JSON.stringify(r.data.error))
    return r.data
  }
  function bookingBody(extra={}){
    return {providerId,serviceId,addressId:userAddress,issueTags:['تسريب مياه'],
      problemDescription:'مشكلة تجريبية قصيرة',urgency:'scheduled',slotId:null,
      paymentMethod:'cash',note:null,...extra}
  }
  async function createBooking(token=user,key='bk',extra={}){
    return api('/bookings',bookingBody(extra),200,{token,key})
  }
  async function transition(id,status,token=provider,note=null,code=200){
    return api(`/bookings/${id}/status`,{status,note},code,{token,method:'PUT'})
  }
  async function completeBooking(id,token=provider,userToken=user){
    await transition(id,'confirmed',token)
    await transition(id,'en_route',token)
    const pin=await api(`/bookings/${id}/arrival-pin`,undefined,200,{token:userToken,method:'POST'})
    const verified=await api(`/bookings/${id}/pin`,{pin:pin.pin},200,{token})
    assert.equal(verified.status,'inspecting')
    await transition(id,'in_progress',token)
    return transition(id,'completed',token)
  }
  const slotList=async()=>(await api(`/providers/${providerId}/slots`,undefined,200,{token:user})).items

  await t.test('slot ownership, validation, overlap protection and role guards',async()=>{
    await newSlot(slotBody(72),user,403)
    const r=await raw(provider,'/slots',{...slotBody(72),capacity:0},'POST')
    assert.equal(r.status,400)
    const bad=await raw(provider,'/slots',{startsAt:future(-5),endsAt:future(1),capacity:1},'POST')
    assert.equal(bad.status,409)
    const a=await newSlot(slotBody(72,2))
    assert.equal(a.capacity,2)
    await newSlot({startsAt:a.startsAt,endsAt:a.endsAt,capacity:3},provider,409)
    const closed=await api(`/slots/${a.id}`,{status:'closed'},200,{token:provider,method:'PUT'})
    assert.equal(closed.status,'closed')
    await api(`/slots/${a.id}`,{status:'closed'},200,{token:provider,method:'PUT'})
    await api(`/slots/${a.id}`,{status:'open'},200,{token:provider,method:'PUT'})
    await api(`/slots/${a.id}`,{status:'open'},403,{token:user,method:'PUT'})
    const mine=await api('/slots/mine',undefined,200,{token:provider})
    assert(mine.items.length>=2)
    assert(!/provider_id|user_id/.test(JSON.stringify(mine)))
    const available=await slotList()
    assert(available.some(s=>s.id===a.id&&s.available===2))
    assert(!/user_id|customer/.test(JSON.stringify(available)))
  })

  let mainId,mainInvoice
  await t.test('booking create idempotency, validation and nonparticipant privacy',async()=>{
    const slot=(await slotList())[0]
    const body=bookingBody({slotId:slot.id})
    for(const bad of [
      {...body,extra:'x'},{...body,urgency:'later'},{...body,paymentMethod:'card'},
      {...body,issueTags:'x'},{...body,issueTags:Array(9).fill('x')},
      {...body,problemDescription:''},{...body,slotId:null},
      {...body,userId:'1'},
    ]){
      const r=await raw(user,'/bookings',bad,'POST','bad')
      assert.equal(r.status,400,'bad body '+JSON.stringify(r.data))
    }
    const foreign=await raw(user,'/bookings',{...body,addressId:peerAddress},'POST','bad')
    assert.equal(foreign.status,404)
    assert.equal(foreign.data.error.code,'not_found')
    const noKey=await raw(user,'/bookings',body,'POST')
    assert.equal(noKey.status,400)
    const [first,second]=await Promise.all([
      raw(user,'/bookings',body,'POST','main'),
      raw(user,'/bookings',body,'POST','main'),
    ])
    assert.equal(first.status,200,JSON.stringify(first.data.error))
    assert.equal(second.status,200,JSON.stringify(second.data.error))
    assert.equal(first.data.id,second.data.id)
    mainId=first.data.id
    assert.equal(first.data.status,'pending')
    assert.equal(first.data.version,1)
    assert.equal(first.data.seatNo,1)
    assert.equal(first.data.inspectionFee,'50.00')
    assert(!/user_id|customerId|technicianId|request_hash|idempotency/.test(JSON.stringify(first.data)))
    const conflict=await raw(user,'/bookings',{...body,problemDescription:'نص آخر'},'POST','main')
    assert.equal(conflict.status,409)
    await api('/bookings/'+mainId,undefined,404,{token:peer})
    await api('/bookings/'+mainId,undefined,404,{token:admin})
    const list=await api('/bookings',undefined,200)
    assert(list.items.some(x=>x.id===mainId))
    assert(!/user_id|technician_id|address_snapshot|idempotency/.test(JSON.stringify(list)))
    const providerList=await api('/bookings?role=provider',undefined,200,{token:provider})
    assert(providerList.items.some(x=>x.id===mainId))
    assert(!(await api('/bookings?role=provider',undefined,200)).items.some(x=>x.id===mainId))
    const emergency=await createBooking(user,'emergency',{urgency:'emergency',slotId:null})
    assert.equal(emergency.seatNo,null)
    const emergencyBad=await raw(user,'/bookings',bookingBody({urgency:'emergency',slotId:slot.id}),'POST','eb')
    assert.equal(emergencyBad.status,400)
    mainInvoice=mainId
  })

  await t.test('competing capacity, full slot and emergency lifecycle',async()=>{
    const one=await newSlot(slotBody(80,1))
    const body=bookingBody({slotId:one.id})
    const [a,b]=await Promise.all([
      raw(user,'/bookings',body,'POST','cap-user'),
      raw(peer,'/bookings',{...body,addressId:peerAddress},'POST','cap-peer'),
    ])
    assert.deepEqual([a.status,b.status].sort(),[200,409])
    assert.equal([a,b].find(x=>x.status===409).data.error.code,'slot_full')
    const winner=a.status===200?a.data:b.data
    const winnerToken=a.status===200?user:peer
    await transition(winner.id,'confirmed',provider)
    assert.equal((await api('/bookings/'+winner.id,undefined,200,{token:winnerToken})).status,'confirmed')
    await transition(winner.id,'cancelled',winnerToken)
    const cancelled=await api('/bookings/'+winner.id,undefined,200,{token:winnerToken})
    assert.equal(cancelled.status,'cancelled')
    await api('/bookings/'+winner.id+'/status',{status:'confirmed'},409,{token:provider,method:'PUT'})
  })

  await t.test('expired hold cannot confirm and cancellation releases seat',async()=>{
    const start=Date.now()
    const soon=new Date(start+4000).toISOString().slice(0,19)+'Z'
    const end=new Date(start+3600000).toISOString().slice(0,19)+'Z'
    const slot=await raw(provider,'/slots',{startsAt:soon,endsAt:end,capacity:1},'POST')
    assert.equal(slot.status,200,JSON.stringify(slot.data.error))
    const held=await createBooking(user,'hold',{slotId:slot.data.id})
    assert.equal(held.status,'pending')
    await new Promise(r=>setTimeout(r,4500))
    assert(!(await slotList()).some(item=>item.id===slot.data.id))
    const expired=await transition(held.id,'confirmed',provider,null,409)
    assert.equal(expired.error.code,'hold_expired')
    assert.equal((await api('/bookings/'+held.id,undefined,200)).status,'pending')
    const later=await newSlot(slotBody(100,1))
    const releasedHold=await createBooking(peer,'release',{slotId:later.id,addressId:peerAddress})
    assert.equal(releasedHold.seatNo,1)
    await transition(releasedHold.id,'cancelled',provider)
    const [[reservation]]=await pool.query(`SELECT status FROM slot_reservations WHERE booking_id=?`,[releasedHold.id])
    assert.equal(reservation.status,'released')
    const rebooked=await createBooking(user,'rebook',{slotId:later.id})
    assert.equal(rebooked.status,'pending')
    assert.equal(rebooked.seatNo,1)
  })

  await t.test('expired future hold projects as free and only one competing retry wins',async()=>{
    const slot=await newSlot(slotBody(120))
    // Backdate just this disposable insert. The V010 triggers own the timestamps.
    const db=await pool.getConnection()
    try{
      await db.query('SET timestamp=UNIX_TIMESTAMP()-1200')
      await db.execute(`INSERT INTO service_bookings(booking_code,user_id,provider_id,technician_id,
        provider_service_id,address_id,idempotency_key,request_hash,address_snapshot,service_snapshot,
        inspection_fee_snapshot,issue_tags,problem_description,urgency_type,slot_id,seat_no,payment_method,
        changed_by_user_id)
        SELECT 'GH-EXPIRED',user_id,provider_id,technician_id,provider_service_id,address_id,'stale-hold',
        request_hash,address_snapshot,service_snapshot,inspection_fee_snapshot,issue_tags,problem_description,
        'scheduled',?,1,payment_method,user_id FROM service_bookings WHERE booking_id=?`,[slot.id,mainId])
    }finally{db.destroy()}
    assert.equal((await slotList()).find(x=>x.id===slot.id).available,1)
    const mine=await api('/slots/mine',undefined,200,{token:provider})
    assert.equal(Number(mine.items.find(x=>x.id===slot.id).reserved),0)
    const both=await Promise.all([
      raw(user,'/bookings',bookingBody({slotId:slot.id}),'POST','stale-user'),
      raw(peer,'/bookings',bookingBody({slotId:slot.id,addressId:peerAddress}),'POST','stale-peer')
    ])
    assert.deepEqual(both.map(r=>r.status).sort(),[200,409])
    assert.equal((await slotList()).find(x=>x.id===slot.id).available,0)
    const [[old]]=await pool.query("SELECT status FROM service_bookings WHERE booking_code='GH-EXPIRED'")
    assert.equal(old.status,'cancelled')
  })

  await t.test('legacy PIN expiry, attempt lockout and explicit reissue',async()=>{
    const booking=await createBooking(user,'legacy-pin',{urgency:'emergency'})
    await transition(booking.id,'confirmed')
    await transition(booking.id,'en_route')
    const path='/bookings/'+booking.id
    const legacy=async expired=>{
      const code=String(randomBytes(3).readUIntBE(0,3)%1000000).padStart(6,'0')
      const db=await pool.getConnection()
      try{
        if(expired)await db.query('SET timestamp=UNIX_TIMESTAMP()-900')
        await db.execute(`INSERT INTO booking_pins(booking_id,purpose,verification_pin_hash,key_version,expires_at)
          VALUES(?,'arrival',?,1,NOW(6)+INTERVAL 10 MINUTE)`,
          [booking.id,createHash('sha256').update(booking.id+':'+code).digest()])
      }finally{db.destroy()}
      return code
    }
    const stale=await legacy(true)
    assert.equal((await api(path+'/pin',{pin:stale},409,{token:provider})).error.code,'pin_expired')
    const issued=await api(path+'/arrival-pin',undefined,200,{token:user,method:'POST'})
    const [[row]]=await pool.query('SELECT key_version FROM booking_pins WHERE booking_id=? AND open_guard=1',[booking.id])
    assert.equal(Number(row.key_version),2)
    for(let i=0;i<5;i++){
      const wrong=issued.pin==='000000'?'111111':'000000'
      assert.equal((await api(path+'/pin',{pin:wrong},200,{token:provider})).remaining,4-i)
    }
    await api(path+'/pin',{pin:issued.pin},429,{token:provider})
    await pool.execute('UPDATE booking_pins SET invalidated_at=NOW(6) WHERE booking_id=? AND open_guard=1',[booking.id])
    const outstanding=await legacy(false)
    assert.equal((await api(path+'/pin',{pin:outstanding},200,{token:provider})).status,'inspecting')
  })

  await t.test('technician transitions, one-time arrival PIN, tracking and participant messaging',async()=>{
    const before=await api('/bookings/'+mainId,undefined,200)
    assert.equal(before.role,'customer')
    await transition(mainId,'confirmed',user,null,403)
    await transition(mainId,'en_route',provider,null,409)
    await transition(mainId,'confirmed',provider,'تأكيد الحجز')
    const confirmed=await api('/bookings/'+mainId,undefined,200)
    assert.equal(confirmed.status,'confirmed')
    assert.equal(confirmed.version,2)
    assert.equal(confirmed.history.length,2)
    assert.equal(confirmed.history[1].actor,'technician')
    await api('/bookings/'+mainId+'/status',{status:'en_route'},403,{token:user,method:'PUT'})
    await transition(mainId,'en_route',provider)
    const trackingDenied=await raw(user,'/bookings/'+mainId+'/tracking',{lat:30,lon:31,etaMinutes:10},'PUT')
    assert.equal(trackingDenied.status,403)
    const badTrack=await raw(provider,'/bookings/'+mainId+'/tracking',{lat:91,lon:31,etaMinutes:10},'PUT')
    assert.equal(badTrack.status,400)
    const tracked=await api('/bookings/'+mainId+'/tracking',{lat:30.05,lon:31.05,etaMinutes:12},200,{token:provider,method:'PUT'})
    assert.equal(tracked.tracking.etaMinutes,12)
    const seen=await api('/bookings/'+mainId+'/tracking',undefined,200,{token:user})
    assert.equal(seen.tracking.lat,30.05)
    await api('/bookings/'+mainId+'/tracking',undefined,404,{token:peer})
    const sent=await api('/bookings/'+mainId+'/messages',{body:'أنا في الطريق'},200,{token:provider})
    assert.equal(sent.items.length,1)
    assert.equal(sent.items[0].sender,'technician')
    const reply=await api('/bookings/'+mainId+'/messages',{body:'تمام'},200,{token:user})
    assert.equal(reply.items.length,2)
    assert(!/user_id|sender_user_id|phone/.test(JSON.stringify(reply)))
    await api('/bookings/'+mainId+'/messages',{body:'x'},404,{token:peer})
    const read=await api('/bookings/'+mainId+'/messages/read',{},200,{token:user,method:'PUT'})
    assert.equal(read.updated,1)
    const unread=await api('/bookings/'+mainId,undefined,200,{token:provider})
    assert.equal(unread.unread,1)
    await api('/bookings/'+mainId+'/arrival-pin',undefined,403,{token:provider,method:'POST'})
    const pin=await api('/bookings/'+mainId+'/arrival-pin',undefined,200,{token:user,method:'POST'})
    assert.match(pin.pin,/^\d{6}$/)
    const wrong=await api('/bookings/'+mainId+'/pin',{pin:pin.pin==='000000'?'111111':'000000'},200,{token:provider})
    assert.equal(wrong.verified,false)
    const [[{attempts}]]=await pool.query('SELECT attempts FROM booking_pins WHERE booking_id=? AND consumed_at IS NULL',[mainId])
    assert.equal(Number(attempts),1)
    await api('/bookings/'+mainId+'/pin',{pin:pin.pin},403,{token:user})
    const inspected=await api('/bookings/'+mainId+'/pin',{pin:pin.pin},200,{token:provider})
    assert.equal(inspected.status,'inspecting')
    assert.equal((await api('/bookings/'+mainId+'/tracking',undefined,200,{token:user})).tracking,null)
    await transition(mainId,'inspecting',provider,null,409)
    await api('/bookings/'+mainId+'/pin',{pin:pin.pin},409,{token:provider})
    await transition(mainId,'in_progress',provider)
    const done=await transition(mainId,'completed',provider)
    assert.equal(done.status,'completed')
    assert.equal(done.invoiceId!==null,true)
    mainInvoice=done
    await api('/bookings/'+mainId+'/messages',{body:'بعد الإغلاق'},409,{token:user})
  })

  let invoiceId
  await t.test('draft invoice lines, exact totals, issue, simulated payment idempotency and warranty',async()=>{
    const draft=await api(`/bookings/${mainId}/invoice`,undefined,200,{token:user})
    assert.equal(draft.paymentStatus,'draft')
    assert.match(draft.number,/^GHI-[a-f0-9]{20}$/)
    assert.equal(draft.inspection,'0.00')
    assert.equal(draft.lines.length,1)
    assert.equal(draft.lines[0].type,'inspection')
    assert.equal(draft.lines[0].total,'50.00')
    invoiceId=draft.id
    await api(`/bookings/${mainId}/invoice/lines`,{lines:[{type:'labor',description:'عمل',quantity:'1.5',unitPrice:'20.01'}]},403,{token:user,method:'PUT'})
    const updated=await api(`/bookings/${mainId}/invoice/lines`,{lines:[
      {type:'labor',description:'أجرة يد',quantity:'1.5',unitPrice:'20.01'},
      {type:'parts',description:'قطعة',quantity:'1',unitPrice:'10.50'},
      {type:'platform_fee',description:'رسوم المنصة',quantity:'1',unitPrice:'3.00'},
    ]},200,{token:provider,method:'PUT'})
    assert.equal(updated.lines.length,4)
    const entry=(quantity,unitPrice)=>({type:'labor',description:'حدود',quantity,unitPrice})
    for(const lines of [
      [entry('1000000','0.01')],[entry('0','100')],[entry('1','100000000')],
      [entry('2','50000000.00')],[entry('1','99999949.99'),entry('0.50','0.01')],
      [entry('1','2.345')],[entry('1e2','10')],[entry('1','-1')]
    ])await api('/bookings/'+mainId+'/invoice/lines',{lines},400,{token:provider,method:'PUT'})
    const unchanged=await api('/bookings/'+mainId+'/invoice',undefined,200,{token:provider})
    assert.deepEqual(unchanged.lines,updated.lines)
    await api(`/bookings/${mainId}/invoice/issue`,undefined,403,{token:user,method:'POST'})
    const issued=await api(`/bookings/${mainId}/invoice/issue`,undefined,200,{token:provider,method:'POST'})
    assert.equal(issued.paymentStatus,'unpaid')
    assert.equal(issued.inspection,'50.00')
    assert.equal(issued.labor,'30.02')
    assert.equal(issued.parts,'10.50')
    assert.equal(issued.platformFee,'3.00')
    assert.equal(issued.discount,'0.00')
    assert.equal(issued.total,'93.52')
    await api(`/bookings/${mainId}/invoice/issue`,undefined,409,{token:provider,method:'POST'})
    await api(`/bookings/${mainId}/invoice/lines`,{lines:[]},409,{token:provider,method:'PUT'})
    assert(!/idempotency|request_hash|simulation_reference|actor_user_id/.test(JSON.stringify(issued)))
    await api(`/invoices/${invoiceId}/pay`,{},403,{token:provider,key:'pay-p'})
    const badKey=await raw(user,`/invoices/${invoiceId}/pay`,{},'POST')
    assert.equal(badKey.status,400)
    const [p1,p2]=await Promise.all([
      raw(user,`/invoices/${invoiceId}/pay`,{},'POST','pay-1'),
      raw(user,`/invoices/${invoiceId}/pay`,{},'POST','pay-1'),
    ])
    assert.equal(p1.status,200,JSON.stringify(p1.data.error))
    assert.equal(p2.status,200,JSON.stringify(p2.data.error))
    assert.equal(p1.data.payment.id,p2.data.payment.id)
    assert.equal(p1.data.payment.amount,'93.52')
    assert.equal(p1.data.payment.result,'succeeded')
    assert.equal(p1.data.invoice.paymentStatus,'paid')
    assert.equal(p1.data.invoice.warranty.status,'active')
    assert.equal(p1.data.invoice.warranty.duration_days,undefined)
    const replay=await raw(user,`/invoices/${invoiceId}/pay`,{simulate:'declined'},'POST','pay-1')
    assert.equal(replay.status,409)
    const customerAgain=await raw(peer,`/invoices/${invoiceId}/pay`,{},'POST','pay-3')
    assert.equal(customerAgain.status,404)
    const second=await raw(user,`/invoices/${invoiceId}/pay`,{},'POST','pay-4')
    assert.equal(second.status,409)
    assert.equal(second.data.error.code,'already_paid')
  })

  await t.test('declined payment retries and zero invoice settlement',async()=>{
    const emergency=await createBooking(user,'zero-emergency',{urgency:'emergency'})
    await completeBooking(emergency.id)
    await api(`/bookings/${emergency.id}/invoice/lines`,{lines:[]},200,{token:provider,method:'PUT'})
    // Keep inspection fee; provider cannot change it. Issue and settle exact amount.
    const issued=await api(`/bookings/${emergency.id}/invoice/issue`,undefined,200,{token:provider,method:'POST'})
    assert.equal(issued.total,'50.00')
    const declined=await api(`/invoices/${issued.id}/pay`,{simulate:'declined'},200,{token:user,key:'decline-1'})
    assert.equal(declined.payment.result,'declined')
    assert.equal(declined.invoice.paymentStatus,'unpaid')
    assert.equal(declined.invoice.warranty,null)
    const replay=await api(`/invoices/${issued.id}/pay`,{simulate:'declined'},200,{token:user,key:'decline-1'})
    assert.equal(replay.payment.id,declined.payment.id)
    const paid=await api(`/invoices/${issued.id}/pay`,{},200,{token:user,key:'decline-2'})
    assert.equal(paid.payment.result,'succeeded')
    assert.equal(paid.invoice.paymentStatus,'paid')
    assert.equal(paid.invoice.warranty.status,'active')
    await pool.query('UPDATE service_providers SET inspection_fee=0 WHERE provider_id=?',[providerId])
    const free=await createBooking(user,'zero-invoice',{urgency:'emergency'})
    assert.equal(free.inspectionFee,'0.00')
    await completeBooking(free.id)
    const freeIssued=await api(`/bookings/${free.id}/invoice/issue`,undefined,200,{token:provider,method:'POST'})
    assert.equal(freeIssued.total,'0.00')
    const freePaid=await api(`/invoices/${freeIssued.id}/pay`,{},200,{token:user,key:'zero-pay'})
    assert.equal(freePaid.payment.operation,'zero_settlement')
    assert.equal(freePaid.payment.method,'none')
    assert.equal(freePaid.payment.amount,'0.00')
    assert.equal(freePaid.invoice.paymentStatus,'paid')
    assert.equal(freePaid.invoice.warranty.status,'active')
  })

  await t.test('warranty claim, review eligibility, public review and exact report target',async()=>{
    const claimed=await api(`/invoices/${invoiceId}/warranty/claim`,{},200,{token:user})
    assert(claimed.invoice.warranty.claimedAt)
    assert.equal(claimed.invoice.warranty.status,'claimed')
    await api(`/invoices/${invoiceId}/warranty/claim`,{},409,{token:user})
    await api(`/invoices/${invoiceId}/warranty/claim`,{},404,{token:peer})
    await api(`/bookings/${mainId}/review`,{rating:5,comment:'ممتاز',tags:['سريع']},403,{token:provider})
    await api(`/bookings/${mainId}/review`,{rating:6,tags:[]},400,{token:user})
    for(const extra of [{comment:'example@example.invalid'},{tags:['٠١٠ ٠٠٠٠ ٠٠٢٣']}]){
      const invalid=await api('/bookings/'+mainId+'/review',{rating:5,...extra},400,{token:user})
      assert.equal(invalid.error.code,'private_contact')
    }
    const review=await api(`/bookings/${mainId}/review`,{rating:5,comment:'ممتاز',tags:['سريع']},200,{token:user})
    assert.equal(review.rating,5)
    await api(`/bookings/${mainId}/review`,{rating:4,tags:[]},409,{token:user})
    const [[stats]]=await pool.query('SELECT rating_sum,reviews_count,completed_jobs_count FROM service_providers WHERE provider_id=?',[providerId])
    assert.equal(Number(stats.rating_sum),5)
    assert.equal(Number(stats.reviews_count),1)
    assert(Number(stats.completed_jobs_count)>=2)
    const list=await api(`/providers/${providerId}/reviews`,undefined,200,{token:peer})
    assert.equal(list.items[0].rating,5)
    assert(!/user_id|booking_id/.test(JSON.stringify(list)))
    const report=await fetch(base+'/api/v1/community/reports',{method:'POST',
      headers:{Authorization:'Bearer '+peer,'Content-Type':'application/json','Idempotency-Key':'review-report'},
      body:JSON.stringify({kind:'review',targetId:list.items[0].id,category:'fake_review',description:'Synthetic review concern'})})
    assert.equal(report.status,200)
  })

  await t.test('admin refunds, disputes, exact decimals and concurrent retry',async()=>{
    const open=await api(`/invoices/${invoiceId}/disputes`,{reason:'خلاف تجريبي'},200,{token:user})
    assert.equal(open.invoice.paymentStatus,'disputed')
    const blocked=await raw(admin,`/invoices/${invoiceId}/refund`,{},'POST','refund-blocked')
    assert.equal(blocked.status,409)
    const queue=await api('/admin/disputes?status=open',undefined,200,{token:admin})
    const dispute=queue.items.find(x=>x.invoiceId===invoiceId)
    assert(dispute)
    await api('/admin/disputes/'+dispute.id,{status:'resolved',resolution:'مراجعة'},403,{token:user,method:'PUT'})
    await api('/admin/disputes/'+dispute.id,{status:'resolved',resolution:'تمت المراجعة'},200,{token:admin,method:'PUT'})
    await api('/admin/disputes/'+dispute.id,{status:'dismissed',resolution:'مرة أخرى'},409,{token:admin,method:'PUT'})
    const invoices=await api('/admin/invoices?status=paid',undefined,200,{token:admin})
    assert(invoices.items.some(x=>x.id===invoiceId))
    await api('/admin/invoices?status=paid',undefined,403,{token:provider})
    await api(`/invoices/${invoiceId}/refund`,{},403,{token:user,key:'refund-u'})
    const [r1,r2]=await Promise.all([
      raw(admin,`/invoices/${invoiceId}/refund`,{},'POST','refund-1'),
      raw(admin,`/invoices/${invoiceId}/refund`,{},'POST','refund-1'),
    ])
    assert.equal(r1.status,200,JSON.stringify(r1.data.error))
    assert.equal(r2.status,200,JSON.stringify(r2.data.error))
    assert.equal(r1.data.payment.id,r2.data.payment.id)
    assert.equal(r1.data.payment.operation,'refund')
    assert.equal(r1.data.invoice.paymentStatus,'refunded')
    assert.equal(r1.data.invoice.warranty.status,'voided')
    const second=await raw(admin,`/invoices/${invoiceId}/refund`,{},'POST','refund-2')
    assert.equal(second.status,409)
    const [[sum]]=await pool.query(`SELECT SUM(signed_amount) total FROM provider_earnings_ledger WHERE invoice_id=?`,[invoiceId])
    assert.equal(String(sum.total),'0.00')
    const [[{count}]]=await pool.query('SELECT COUNT(*) count FROM payment_transactions WHERE invoice_id=?',[invoiceId])
    assert.equal(Number(count),2)
  })
}
