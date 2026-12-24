import {project} from './projection.js'

// Synthetic provider, service, address and slot fixture for the disposable demo and tests.
export async function seedBooking(db){
  const [[{name}]]=await db.query('SELECT DATABASE() name')
  if(name!=='auth_test')throw Error('Disposable fixtures only')
  const [[admin]]=await db.query("SELECT user_id FROM users WHERE phone_number='+201000000022'")
  await db.query(`INSERT INTO users(full_name,phone_number,role,governorate_id,is_phone_verified,status)
    VALUES ('فني حجوزات تجريبي','+201000000026','provider',1,1,'active')`)
  const [[provider]]=await db.query("SELECT user_id FROM users WHERE phone_number='+201000000026'")
  await db.query(`INSERT INTO service_providers(user_id,category_id,governorate_id,neighborhood_id,
    location,bio_ar,inspection_fee,availability_status)
    SELECT ?,category_id,1,1,ST_GeomFromText('POINT(30 31)',4326),
      'فني صيانة تجريبي للاختبار',50.00,'offline'
    FROM service_categories WHERE category_kind='provider_service' ORDER BY category_id LIMIT 1`,[provider.user_id])
  await db.query(`UPDATE service_providers SET verification_status='approved',moderation_revision=1,
    moderator_id=?,moderation_reason='Synthetic initial approval'
    WHERE user_id=?`,[admin.user_id,provider.user_id])
  await db.query(`INSERT INTO provider_services(provider_id,service_name_ar,indicative_price)
    SELECT provider_id,'إصلاح تجريبي',100.00 FROM service_providers WHERE user_id=?`,[provider.user_id])
  await project(db,provider.user_id)
  const [[profile]]=await db.query('SELECT provider_id FROM service_providers WHERE user_id=?',[provider.user_id])
  for(const phone of ['+201000000023','+201000000025']){
    await db.query(`INSERT INTO user_addresses(user_id,governorate_id,neighborhood_id,label,
      street_details,location,is_default)
      SELECT user_id,1,1,?,?,ST_GeomFromText('POINT(31 30)',4326,'axis-order=long-lat'),1
      FROM users WHERE phone_number=?`,[phone==='+201000000023'?'سكن تجريبي':'عنوان زميل تجريبي',
      'عنوان افتراضي للاختبار',phone])
  }
  await db.query(`INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity)
    VALUES (?,NOW(6)+INTERVAL 1 DAY,NOW(6)+INTERVAL 1 DAY+INTERVAL 2 HOUR,2)`,[profile.provider_id])
  await db.query(`INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity)
    VALUES (?,NOW(6)+INTERVAL 2 DAY,NOW(6)+INTERVAL 2 DAY+INTERVAL 2 HOUR,1)`,[profile.provider_id])
}
