// Use only after seedDirectory in the disposable demo or integration database.
export async function seedLiving(db){
  const [[{name}]]=await db.query('SELECT DATABASE() name')
  if(name!=='auth_test')throw Error('Disposable fixtures only')
  await db.query("INSERT INTO lifestyle_tags(slug,name_ar) VALUES ('early','استيقاظ مبكر'),('tidy','منظم'),('study','أحب الدراسة')")
  await db.query("INSERT INTO budget_categories(slug,name_ar,icon_key) VALUES ('rent','السكن','house'),('food','الطعام','food'),('travel','المواصلات','bus')")
  await db.query("INSERT INTO users(full_name,phone_number,role,governorate_id,is_phone_verified,status) VALUES ('زميل تجريبي','+201000000025','user',1,1,'active')")
  await db.query(`INSERT INTO roommate_profiles(user_id,governorate_id,neighborhood_id,budget_min,budget_max,quiet_level,
    preferred_quiet_min,preferred_quiet_max,move_in_date,visibility)
    SELECT user_id,1,1,500,4000,3,2,4,UTC_DATE(),'visible' FROM users WHERE phone_number='+201000000025'`)
  await db.query("INSERT INTO roommate_profile_tags VALUES(1,1,'self'),(1,2,'preferred')")
}
