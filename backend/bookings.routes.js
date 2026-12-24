import {authenticatedRouter,check,one} from './auth.js'
import {fields,text} from './account.js'
import {changeStatus,createBooking,detail,listBookings,lockBooking} from './booking.js'

function photo(value){
  const url=text(value,1024)
  check(URL.canParse(url))
  const parsed=new URL(url)
  check(parsed.protocol==='https:'&&!parsed.username&&!parsed.password)
  return url
}

async function customerBooking(db,item){
  check(item?.role==='customer',404,'not_found')
  const image=await one(db,`SELECT image_url FROM booking_photos
    WHERE booking_id=? ORDER BY photo_id LIMIT 1`,[item.id])
  return {...item,photo_url:image?.image_url??null,problem_category:item.issueTags[0]??null,
    description:item.problemDescription,timing_mode:item.urgency,inspection_fee:item.inspectionFee,
    address_title:item.address.label,address_details:item.address.streetDetails,address_note:item.address.landmarkNotes}
}

async function create(db,user,req){
  const {photoUrl,problemCategory,description,timingMode,...body}=req.body??{}
  if(problemCategory!==undefined){
    check(body.issueTags===undefined)
    body.issueTags=[text(problemCategory,60)]
  }
  if(description!==undefined){
    check(body.problemDescription===undefined)
    body.problemDescription=description
  }
  if(timingMode!==undefined){
    check(body.urgency===undefined)
    body.urgency=timingMode
  }
  const item=await createBooking(db,user,{body,get:name=>req.get(name)},photoUrl==null?null:photo(photoUrl))
  return {message:'Booking created',booking:await customerBooking(db,item)}
}

async function update(db,user,{params,body}){
  const booking=await lockBooking(db,user,params.id)
  check(booking.role==='customer',404,'not_found')
  check(booking.status==='pending',409,'not_pending')
  fields(body,['photoUrl','problemCategory','description','problemDescription','issueTags','timingMode',
    'urgency','requestedDay','timeSlot','slotId','address','addressId','providerId','serviceId','paymentMethod'])
  if('description' in body)text(body.description,200)
  if('problemDescription' in body)text(body.problemDescription,200)
  check(Object.keys(body).every(k=>k==='photoUrl'),409,'immutable_booking_terms')
  const url=photo(body.photoUrl)
  const [photos]=await db.execute(`SELECT photo_id FROM booking_photos
    WHERE booking_id=? ORDER BY photo_id LIMIT 2 FOR UPDATE`,[params.id])
  check(photos.length<=1,409,'multiple_photos')
  if(photos.length){
    await db.execute('UPDATE booking_photos SET image_url=?,uploaded_at=NOW(6) WHERE booking_id=? AND photo_id=?',
      [url,params.id,photos[0].photo_id])
  }else{
    await db.execute('INSERT INTO booking_photos(booking_id,image_url) VALUES(?,?)',[params.id,url])
  }
  return {booking:await customerBooking(db,await detail(db,user,params.id))}
}

async function cancel(db,user,{params,body}){
  if(body!==undefined)check(body&&!Array.isArray(body)&&Object.keys(body).every(k=>k==='note'))
  const item=await changeStatus(db,user,params.id,{status:'cancelled',note:body?.note},true)
  return {message:'Booking cancelled',booking:await customerBooking(db,item)}
}

export function createBookingsRouter(pool,throttle){
  const {api,route}=authenticatedRouter(pool,'32kb',throttle)
  route('post','/',[],create,['user'],201)
  route('get','/my',['offset'],async(db,user,req)=>{
    const {items,next}=await listBookings(db,user,req.query,true)
    return {bookings:items,next}
  },['user'])
  route('get','/:id',[],async(db,user,req)=>({
    booking:await customerBooking(db,await detail(db,user,req.params.id))
  }),['user'])
  route('patch','/:id',[],update,['user'])
  route('patch','/:id/cancel',[],cancel,['user'])
  return api
}
