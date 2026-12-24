// Only called on the fresh disposable auth_test instance.
export async function seedDirectory(db){
  const [[{dbName}]]=await db.query('SELECT DATABASE() dbName')
  if(dbName!=='auth_test')throw Error('Disposable fixtures only')
  await db.query(`INSERT INTO users(full_name,phone_number,role,governorate_id,is_phone_verified,status) VALUES
    ('فني تجريبي','+201000000021','provider',1,1,'active'),
    ('مشرف تجريبي','+201000000022','admin',1,1,'active'),
    ('زائر تجريبي','+201000000023','user',1,1,'active'),
    ('فني ثان تجريبي','+201000000024','provider',1,1,'active')`)
  for(const [name,lat] of [['مَقْهَى تجريبي ألف',30.002],['مطعم تجريبي بعيد',30.2]]){
    await db.execute(`INSERT INTO places(category_id,governorate_id,neighborhood_id,location,name_ar,address_ar,opening_hours_ar)
      SELECT category_id,1,1,ST_GeomFromText(?,4326),?,'موقع افتراضي للتجربة','تجريبي' FROM service_categories WHERE slug='restaurants'`,
      ['POINT('+lat+' 31.001)',name])
  }
  await db.query(`INSERT INTO starter_checklist_items(governorate_id,title_ar,description_ar,priority)
    VALUES(1,'استكشف الحي','احفظ موقعاً من الدليل التجريبي','optional')`)
  await db.query(`INSERT INTO local_tips(governorate_id,title_ar,body_ar,author_label)
    VALUES(1,'قبل الخروج','راجع ساعات العمل قبل الزيارة','دليل تجريبي')`)
}
