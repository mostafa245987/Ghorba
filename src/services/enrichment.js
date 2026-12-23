const { TTLCache } = require('./cache');

const USER_AGENT =
  process.env.NOMINATIM_USER_AGENT || 'MoghtarebGuideApp/1.0 (contact@moghtareb.app)';

const wikiCache = new TTLCache({ defaultTtlMs: 24 * 60 * 60 * 1000, maxEntries: 600 });

const RELIGION_AR = {
  muslim: 'إسلامي',
  christian: 'مسيحي',
  jewish: 'يهودي',
};

const PAYMENT_AR = {
  cash: 'نقداً',
  visa: 'فيزا',
  mastercard: 'ماستركارد',
  debit_cards: 'بطاقة خصم',
  credit_cards: 'بطاقة ائتمان',
};

/**
 * Extracts real, verified Arabic detail tags from OpenStreetMap tags/extratags.
 * Never invents missing information.
 */
function extractOsmDetails(tags = {}) {
  const features = [];

  if (tags.emergency === 'yes') features.push('خدمة طوارئ');
  if (tags.wheelchair === 'yes') features.push('مناسب للكراسي المتحركة');
  else if (tags.wheelchair === 'limited') features.push('دخول محدود للكراسي المتحركة');
  if (tags.air_conditioning === 'yes') features.push('مكيّف');
  if (tags.internet_access === 'wlan' || tags.internet_access === 'yes') {
    features.push('واي فاي متوفر');
  }
  if (tags.takeaway === 'yes') features.push('تيك أواي');
  if (tags.delivery === 'yes') features.push('خدمة توصيل');
  if (tags.outdoor_seating === 'yes') features.push('جلسات خارجية');
  if (tags.drive_through === 'yes') features.push('طلب من السيارة');
  if (tags.opening_hours === '24/7') features.push('مفتوح 24 ساعة');

  const payments = [];
  for (const [key, label] of Object.entries(PAYMENT_AR)) {
    if (tags[`payment:${key}`] === 'yes') payments.push(label);
  }
  if (payments.length > 0) {
    features.push(`الدفع: ${payments.join('، ')}`);
  }

  const operator = (tags.operator || '').trim() || null;
  const speciality = (tags['healthcare:speciality'] || '').trim() || null;
  const cuisine = (tags.cuisine || '').trim() || null;
  const religion = tags.religion ? RELIGION_AR[tags.religion.toLowerCase()] || tags.religion : null;

  return {
    features,
    operator,
    speciality: speciality ? speciality.replace(/;/g, '، ') : null,
    cuisine: cuisine ? cuisine.replace(/;/g, '، ') : null,
    religion,
    wikipedia: (tags.wikipedia || '').trim() || null,
    wikidata: (tags.wikidata || '').trim() || null,
  };
}

/**
 * Fetches a real photo thumbnail and summary strictly matching an OSM wikipedia tag
 * (e.g. "en:Mansoura University" or "ar:جامعة المنصورة").
 */
async function fetchWikipediaSummary(wikipediaTag) {
  if (!wikipediaTag || typeof wikipediaTag !== 'string') return null;

  const sep = wikipediaTag.indexOf(':');
  const lang = sep > 0 ? wikipediaTag.slice(0, sep).trim().toLowerCase() : 'ar';
  const title = sep > 0 ? wikipediaTag.slice(sep + 1).trim() : wikipediaTag.trim();
  if (!title || !/^[a-z]{2,3}$/.test(lang)) return null;

  const cacheKey = `wiki:${lang}:${title.toLowerCase()}`;
  const cached = wikiCache.get(cacheKey);
  if (cached !== null) return cached;

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 3500);

  try {
    const url = `https://${lang}.wikipedia.org/api/rest_v1/page/summary/${encodeURIComponent(title)}`;
    const res = await fetch(url, {
      headers: { 'User-Agent': USER_AGENT },
      signal: controller.signal,
    });
    if (!res.ok) {
      wikiCache.set(cacheKey, false, 60 * 60 * 1000);
      return null;
    }

    const json = await res.json();
    const imageUrl = json?.thumbnail?.source || json?.originalimage?.source || null;
    const summary = (json?.extract || json?.description || '').trim() || null;
    const pageUrl = json?.content_urls?.desktop?.page || null;

    const result = {
      imageUrl: imageUrl && /^https:\/\//.test(imageUrl) ? imageUrl : null,
      description: summary && summary.length > 260 ? `${summary.slice(0, 257)}...` : summary,
      wikiUrl: pageUrl,
    };

    wikiCache.set(cacheKey, result);
    return result;
  } catch (_err) {
    return null;
  } finally {
    clearTimeout(timeout);
  }
}

/**
 * Enriches a place object using its exact Wikipedia tag (if present) without altering any other field.
 */
async function enrichPlaceWithWikipedia(place) {
  if (!place || !place.wikipedia) return place;
  if (place.hasRealPhoto && place.description) return place;

  const wiki = await fetchWikipediaSummary(place.wikipedia);
  if (!wiki) return place;

  const updated = { ...place };
  if (!updated.imageUrl && wiki.imageUrl) {
    updated.imageUrl = wiki.imageUrl;
    updated.hasRealPhoto = true;
    updated.photoSource = 'Wikimedia Commons';
  }
  if (!updated.description && wiki.description) {
    updated.description = wiki.description;
  }
  if (!updated.website && wiki.wikiUrl) {
    updated.wikiUrl = wiki.wikiUrl;
  }
  return updated;
}

async function enrichPlacesList(places, maxLookups = 8) {
  if (!Array.isArray(places) || places.length === 0) return places;
  let lookups = 0;
  const enriched = await Promise.all(
    places.map(async (p) => {
      if (p.wikipedia && !p.hasRealPhoto && lookups < maxLookups) {
        lookups += 1;
        return enrichPlaceWithWikipedia(p);
      }
      return p;
    })
  );
  return enriched;
}

module.exports = {
  extractOsmDetails,
  fetchWikipediaSummary,
  enrichPlaceWithWikipedia,
  enrichPlacesList,
};
