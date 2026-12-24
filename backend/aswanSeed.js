import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { dirname, join } from 'node:path'

const __dirname = dirname(fileURLToPath(import.meta.url))
const DEFAULT_DATA_PATH = join(__dirname, 'data', 'aswan_seed.json')

/**
 * Idempotently seeds Aswan governorate neighborhoods, optional local_place
 * categories, deduplicated places, and starter guide items into MySQL 8.
 * Never hardcodes governorate_id or mutates existing records.
 */
export async function seedAswan(db, dataPath = DEFAULT_DATA_PATH) {
  const data = JSON.parse(readFileSync(dataPath, 'utf8'))

  const [[gov]] = await db.execute(
    'SELECT governorate_id FROM governorates WHERE name_ar = ?',
    [data.governorate_name_ar],
  )
  if (!gov) {
    throw new Error(
      `Governorate "${data.governorate_name_ar}" not found. Apply V019 first.`,
    )
  }
  const governorateId = gov.governorate_id

  // 1) Ensure local_place categories exist
  for (const cat of data.categories) {
    await db.execute(
      `INSERT INTO service_categories(slug, name_ar, icon_key, category_kind, sort_order)
       SELECT ?, ?, ?, ?, ?
       WHERE NOT EXISTS (SELECT 1 FROM service_categories WHERE slug = ?)`,
      [cat.slug, cat.name_ar, cat.icon_key, cat.category_kind, cat.sort_order, cat.slug],
    )
  }
  const [catRows] = await db.execute(
    "SELECT category_id, slug FROM service_categories WHERE category_kind = 'local_place'",
  )
  const categoryIds = new Map(catRows.map((r) => [r.slug, r.category_id]))

  // 2) Ensure Aswan neighborhoods exist
  for (const n of data.neighborhoods) {
    await db.execute(
      `INSERT INTO neighborhoods(governorate_id, name_ar, center)
       SELECT ?, ?, ST_GeomFromText(?, 4326, 'axis-order=long-lat')
       WHERE NOT EXISTS (
         SELECT 1 FROM neighborhoods WHERE governorate_id = ? AND name_ar = ?
       )`,
      [governorateId, n.name_ar, `POINT(${n.lon} ${n.lat})`, governorateId, n.name_ar],
    )
  }
  const [nRows] = await db.execute(
    'SELECT neighborhood_id, name_ar FROM neighborhoods WHERE governorate_id = ?',
    [governorateId],
  )
  const neighborhoodIds = new Map(nRows.map((r) => [r.name_ar, r.neighborhood_id]))

  // 3) Insert places idempotently (deduped by governorate_id + name_ar)
  let insertedPlaces = 0
  let skippedPlaces = 0
  for (const p of data.places) {
    const categoryId = categoryIds.get(p.category_slug)
    const neighborhoodId = neighborhoodIds.get(p.neighborhood_ar)
    if (!categoryId || !neighborhoodId) {
      throw new Error(
        `Missing category (${p.category_slug}) or neighborhood (${p.neighborhood_ar}) for "${p.name_ar}"`,
      )
    }
    const [existing] = await db.execute(
      'SELECT place_id FROM places WHERE governorate_id = ? AND name_ar = ? LIMIT 1',
      [governorateId, p.name_ar],
    )
    if (existing.length) {
      skippedPlaces++
      continue
    }
    await db.execute(
      `INSERT INTO places(
         category_id, category_kind, governorate_id, neighborhood_id, location,
         name_ar, address_ar, phone_number, is_open_24h, opening_hours_ar,
         is_verified, badge_text_ar, image_url, reviews_count, avg_rating
       ) VALUES (?, 'local_place', ?, ?, ST_GeomFromText(?, 4326, 'axis-order=long-lat'), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        categoryId,
        governorateId,
        neighborhoodId,
        `POINT(${p.lon} ${p.lat})`,
        p.name_ar,
        p.address_ar,
        p.phone_number ?? null,
        p.is_open_24h ? 1 : 0,
        p.opening_hours_ar ?? null,
        p.is_verified ? 1 : 0,
        p.badge_text_ar ?? null,
        p.image_url ?? null,
        p.reviews_count ?? 0,
        p.reviews_count > 0 ? p.avg_rating : 0,
      ],
    )
    insertedPlaces++
  }

  // 4) Seed factual starter guide data for Aswan idempotently
  for (const c of data.emergency_contacts) {
    await db.execute(
      `INSERT INTO emergency_contacts(governorate_id, title_ar, phone_number, category, sort_order)
       SELECT ?, ?, ?, ?, ?
       WHERE NOT EXISTS (
         SELECT 1 FROM emergency_contacts WHERE governorate_id = ? AND title_ar = ?
       )`,
      [governorateId, c.title_ar, c.phone_number, c.category, c.sort_order, governorateId, c.title_ar],
    )
  }

  for (const item of data.checklist_items) {
    await db.execute(
      `INSERT INTO starter_checklist_items(governorate_id, title_ar, description_ar, priority, sort_order)
       SELECT ?, ?, ?, ?, ?
       WHERE NOT EXISTS (
         SELECT 1 FROM starter_checklist_items WHERE governorate_id = ? AND title_ar = ?
       )`,
      [
        governorateId,
        item.title_ar,
        item.description_ar,
        item.priority,
        item.sort_order,
        governorateId,
        item.title_ar,
      ],
    )
  }

  for (const tip of data.local_tips) {
    const neighborhoodId = tip.neighborhood_ar
      ? neighborhoodIds.get(tip.neighborhood_ar) ?? null
      : null
    await db.execute(
      `INSERT INTO local_tips(governorate_id, neighborhood_id, title_ar, body_ar, author_label)
       SELECT ?, ?, ?, ?, ?
       WHERE NOT EXISTS (
         SELECT 1 FROM local_tips WHERE governorate_id = ? AND title_ar = ?
       )`,
      [
        governorateId,
        neighborhoodId,
        tip.title_ar,
        tip.body_ar,
        tip.author_label,
        governorateId,
        tip.title_ar,
      ],
    )
  }

  return {
    governorateId: String(governorateId),
    neighborhoods: data.neighborhoods.length,
    insertedPlaces,
    skippedPlaces,
  }
}
