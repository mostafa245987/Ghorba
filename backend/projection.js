import {one} from './auth.js'
// Called inside the owner's transaction, after locking users first.
export async function project(db,user) {
  const p=await one(db,`SELECT provider_id,full_name,bio_ar FROM service_providers
    JOIN users USING(user_id) WHERE user_id=? FOR UPDATE`,[user])
  if(!p)return
  const names=(await db.execute(`SELECT service_name_ar FROM provider_services
    WHERE provider_id=? AND is_active=1 ORDER BY provider_service_id FOR UPDATE`,[p.provider_id]))[0]
  const values=[p.full_name,p.bio_ar,names.map(s=>s.service_name_ar).join(' ')]
  await db.execute(`INSERT INTO provider_search_documents
    (provider_id,display_name_ar,bio_ar,services_ar,source_version) VALUES(?,?,?,?,1)
    ON DUPLICATE KEY UPDATE display_name_ar=?,bio_ar=?,services_ar=?,source_version=source_version+1`,
    [p.provider_id,...values,...values])
}
