const crypto = require('crypto');
const { TTLCache } = require('./cache');
const { CATEGORY_CONFIG, getCategoryConfig, inferCategoryFromText } = require('./categoryConfig');
const { searchOverpassPlaces } = require('./overpassApi');
const {
  isGooglePlacesEnabled,
  searchGooglePlaces,
  getGooglePlaceDetails,
} = require('./googlePlaces');
const {
  haversineMeters,
  formatDistanceAr,
  isValidCoordinates,
  extractValidImageUrl,
  normalizeUrl,
} = require('./geoUtils');
const {
  extractOsmDetails,
  enrichPlacesList,
  enrichPlaceWithWikipedia,
} = require('./enrichment');
const { deduplicatePlaces } = require('./aiClassifier');
const { getDb } = require('../config/db');

const USER_AGENT =
  process.env.NOMINATIM_USER_AGENT || 'MoghtarebGuideApp/1.0 (contact@moghtareb.app)';
const NOMINATIM_BASE = 'https://nominatim.openstreetmap.org';

const PLACES_TTL_MS = Number(process.env.PLACES_CACHE_TTL_MS) || 60 * 60 * 1000;
const GEOCODE_TTL_MS = Number(process.env.GEOCODE_CACHE_TTL_MS) || 24 * 60 * 60 * 1000;

const placesCache = new TTLCache({ defaultTtlMs: PLACES_TTL_MS, maxEntries: 300 });
const geocodeCache = new TTLCache({ defaultTtlMs: GEOCODE_TTL_MS, maxEntries: 300 });
const placeDetailsCache = new TTLCache({ defaultTtlMs: PLACES_TTL_MS, maxEntries: 1000 });

async function nominatimRequest(endpoint, params) {
  const url = `${NOMINATIM_BASE}/${endpoint}?${new URLSearchParams({
    format: 'jsonv2',
    'accept-language': 'ar',
    addressdetails: '1',
    extratags: '1',
    ...params,
  }).toString()}`;

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 7000);
  try {
    const res = await fetch(url, {
      headers: { 'User-Agent': USER_AGENT },
      signal: controller.signal,
    });
    if (!res.ok) {
      throw new Error(`Nominatim HTTP ${res.status}`);
    }
    return await res.json();
  } finally {
    clearTimeout(timeout);
  }
}

function buildViewbox(lat, lon, delta = 0.032) {
  const left = (lon - delta).toFixed(4);
  const right = (lon + delta).toFixed(4);
  const top = (lat + delta).toFixed(4);
  const bottom = (lat - delta).toFixed(4);
  return `${left},${top},${right},${bottom}`;
}

function formatNominatimAddress(item, fallbackDistrict, fallbackCity) {
  const addr = item.address || {};
  const parts = [];
  if (addr.road) parts.push(addr.road);
  const area = addr.neighbourhood || addr.suburb || addr.quarter || fallbackDistrict;
  if (area && !parts.includes(area)) parts.push(area);
  const city = addr.city || addr.town || addr.state || fallbackCity;
  if (city && !parts.includes(city)) parts.push(city);
  return parts.length ? parts.join('، ') : null;
}

const SKIPPED_OSM_CATEGORIES = new Set([
  'highway',
  'boundary',
  'landuse',
  'place',
  'waterway',
  'natural',
  'railway_line',
]);

const SKIPPED_OSM_TYPES = new Set([
  'house',
  'residential',
  'unclassified',
  'tertiary',
  'secondary',
  'primary',
  'service',
  'footway',
  'street',
  'suburb',
  'neighbourhood',
  'city',
  'administrative',
]);

const ARABIC_KEYWORD_TO_CATEGORY = [
  { pattern: /^(صيدليه|صيدليات|اجزاخانه|pharmacy|pharmacies)$/i, categoryId: 'health', amenity: 'pharmacy' },
  { pattern: /^(مستشفي|مستشفيات|hospital|hospitals)$/i, categoryId: 'health', amenity: 'hospital' },
  { pattern: /^(عياده|عيادات|دكتور|طبيب|مركز طبي|clinic|doctor)$/i, categoryId: 'health', amenity: 'clinic' },
  { pattern: /^(مطعم|مطاعم|اكل|restaurant|restaurants)$/i, categoryId: 'food', amenity: 'restaurant' },
  { pattern: /^(كافيه|كافيهات|مقهي|قهوه|cafe|coffee)$/i, categoryId: 'food', amenity: 'cafe' },
  { pattern: /^(بنك|بنوك|bank|banks)$/i, categoryId: 'banks', amenity: 'bank' },
  { pattern: /^(atm|صراف|صراف الي|ماكينه صراف)$/i, categoryId: 'banks', amenity: 'atm' },
  { pattern: /^(فندق|فنادق|هوتيل|سكن|hotel|hotels)$/i, categoryId: 'housing', q: 'hotel' },
  { pattern: /^(سوبرماركت|سوبر ماركت|ماركت|هايبر|بقاله|supermarket|grocery)$/i, categoryId: 'essentials', q: 'supermarket' },
  { pattern: /^(مسجد|مساجد|جامع|جوامع|mosque)$/i, categoryId: 'religious', amenity: 'place_of_worship' },
  { pattern: /^(كنيسه|كنائس|church)$/i, categoryId: 'religious', amenity: 'place_of_worship' },
  { pattern: /^(بريد|مكتب بريد|post office)$/i, categoryId: 'government', amenity: 'post_office' },
  { pattern: /^(شرطه|قسم شرطة|قسم|police)$/i, categoryId: 'government', amenity: 'police' },
  { pattern: /^(مدرسه|مدارس|school|schools)$/i, categoryId: 'education', amenity: 'school' },
  { pattern: /^(جامعه|جامعات|كليه|university)$/i, categoryId: 'education', amenity: 'university' },
  { pattern: /^(مول|مولات|mall)$/i, categoryId: 'shopping', q: 'mall' },
  { pattern: /^(مخبز|فرن|حلواني|bakery)$/i, categoryId: 'shopping', q: 'bakery' },
  { pattern: /^(مترو|محطه مترو|محطه|قطار|subway|metro|station)$/i, categoryId: 'transport', q: 'station' },
];

function normalizeSearchArabic(value) {
  return (value || '')
    .toString()
    .trim()
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670]/g, '')
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/\s+/g, ' ');
}

function matchArabicKeyword(searchText) {
  const norm = normalizeSearchArabic(searchText);
  if (!norm) return null;
  for (const rule of ARABIC_KEYWORD_TO_CATEGORY) {
    if (rule.pattern.test(norm)) return rule;
  }
  return null;
}

function isRealPoiItem(item, name, { isFreeText = false, hasExplicitName = true } = {}) {
  if (!name || name.length < 2) return false;
  // Filter out pure numeric house numbers like "15"
  if (/^\d+$/.test(name)) return false;

  const cat = (item.category || item.class || '').toLowerCase();
  const type = (item.type || '').toLowerCase();

  // Even for free-text queries, reject highways/roads/routes/administrative boundaries
  if (SKIPPED_OSM_CATEGORIES.has(cat) && type !== 'bus_stop') return false;
  if (cat === 'highway' && type !== 'bus_stop') return false;
  if (cat === 'tourism' && type === 'attraction' && /^loop\s+from/i.test(name)) return false;

  if (!isFreeText) {
    // Reject unnamed OSM features whose display_name falls back to a street or house number
    if (!hasExplicitName) return false;
    if (SKIPPED_OSM_TYPES.has(type)) return false;
    if (/^(شارع|طريق|ميدان|كوبري|محور|حارة)\s+/i.test(name) && type !== 'station' && type !== 'subway_entrance') {
      return false;
    }
    if (cat === 'leisure' && type === 'garden' && !/مسجد|جامع|مدرس|بنك|صيدل/.test(name)) {
      return false;
    }
  } else {
    // Filter out street names returned by free-text searches unless user literally typed street
    if (/^(شارع|طريق|كوبري|محور|حارة|عمارات)\s+/i.test(name) && !/(شارع|طريق|عمارات)/i.test(item._query || '')) {
      return false;
    }
  }
  return true;
}

function mapNominatimPlace(item, { userLat, userLon, district, city, requestedCategoryId, isFreeText = false }) {
  const lat = Number.parseFloat(item.lat);
  const lon = Number.parseFloat(item.lon);
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;

  const rawName = (item.name || '').trim();
  const displayFirst = (item.display_name || '').split(',')[0].trim();
  const name = rawName || displayFirst;
  if (!isRealPoiItem(item, name, { isFreeText, hasExplicitName: Boolean(rawName) })) return null;

  const categoryId = inferCategoryFromText(
    `${item.category || ''} ${item.type || ''} ${name}`,
    requestedCategoryId
  );
  const catCfg = CATEGORY_CONFIG[categoryId];
  const distanceMeters = haversineMeters(userLat, userLon, lat, lon);
  const extra = item.extratags || {};
  const phone = extra.phone || extra['contact:phone'] || extra['contact:mobile'] || null;
  const website = normalizeUrl(extra.website || extra['contact:website'] || extra.url);
  const openingHours = extra.opening_hours || null;
  const imageUrl = extractValidImageUrl(extra);
  const osmDetails = extractOsmDetails(extra);

  const hash = crypto
    .createHash('md5')
    .update(`nom:${item.osm_type || 'n'}:${item.osm_id || name}`)
    .digest('hex')
    .slice(0, 12);

  return {
    id: `nom-${hash}`,
    osmId: item.osm_id ? `${item.osm_type || 'node'}/${item.osm_id}` : null,
    categoryId,
    categoryTitle: catCfg?.title || 'خدمات عامة',
    badgeText: catCfg?.badgeText || 'مكان قريب',
    name,
    address: formatNominatimAddress(item, district, city),
    lat,
    lon,
    distanceMeters,
    distance: formatDistanceAr(distanceMeters),
    phone,
    website,
    openingHours,
    rating: null, // Never fabricate ratings
    reviewsCount: null,
    reviews: [],
    imageUrl,
    hasRealPhoto: Boolean(imageUrl),
    photoSource: imageUrl ? 'Wikimedia / OSM' : null,
    features: osmDetails.features,
    operator: osmDetails.operator,
    speciality: osmDetails.speciality,
    cuisine: osmDetails.cuisine,
    religion: osmDetails.religion,
    wikipedia: osmDetails.wikipedia,
    wikidata: osmDetails.wikidata,
    source: 'nominatim',
    sourceLabel: 'OpenStreetMap (Nominatim)',
    description: extra.description || extra['description:ar'] || null,
  };
}

async function searchNominatimPlaces({
  lat,
  lon,
  district = '',
  city = '',
  categoryId = '',
  search = '',
  limit = 20,
}) {
  const cleanSearch = (search || '').trim();
  const catCfg = categoryId ? getCategoryConfig(categoryId) : null;
  const viewbox = buildViewbox(lat, lon, cleanSearch ? 0.05 : 0.032);

  const NOMINATIM_AMENITY_MAP = {
    food: ['restaurant', 'cafe'],
    health: ['pharmacy', 'hospital'],
    banks: ['bank', 'atm'],
    essentials: ['marketplace'],
    religious: ['place_of_worship'],
    government: ['post_office', 'police'],
    education: ['school', 'university'],
  };

  const NOMINATIM_SHOP_MAP = {
    essentials: ['supermarket', 'convenience'],
    shopping: ['mall', 'bakery'],
    maintenance: ['hardware', 'car_repair'],
  };

  let queryJobs = [];
  const keywordMatch = cleanSearch ? matchArabicKeyword(cleanSearch) : null;
  const effectiveCategory = keywordMatch?.categoryId || categoryId;

  if (cleanSearch && keywordMatch) {
    if (keywordMatch.amenity) {
      queryJobs = [{ amenity: keywordMatch.amenity, limit: '15', isFreeText: false }];
    } else {
      queryJobs = [{ q: keywordMatch.q, limit: '15', isFreeText: false }];
    }
  } else if (cleanSearch) {
    queryJobs = [{ q: cleanSearch, limit: '15', isFreeText: true }];
  } else if (catCfg && (NOMINATIM_SHOP_MAP[categoryId] || NOMINATIM_AMENITY_MAP[categoryId])) {
    const shopJobs = (NOMINATIM_SHOP_MAP[categoryId] || []).map((shop) => ({
      q: shop,
      limit: '10',
      isFreeText: false,
    }));
    const amenityJobs = (NOMINATIM_AMENITY_MAP[categoryId] || []).map((amenity) => ({
      amenity,
      limit: '10',
      isFreeText: false,
    }));
    queryJobs = [...shopJobs, ...amenityJobs];
  } else if (catCfg) {
    queryJobs = catCfg.nominatimQueries.slice(0, 2).map((q) => ({
      q,
      limit: '10',
      isFreeText: false,
    }));
  } else {
    queryJobs = [
      { amenity: 'pharmacy', limit: '6', isFreeText: false },
      { amenity: 'restaurant', limit: '6', isFreeText: false },
      { amenity: 'hospital', limit: '6', isFreeText: false },
      { amenity: 'cafe', limit: '6', isFreeText: false },
    ];
  }

  const results = [];
  const seen = new Set();

  for (const job of queryJobs) {
    try {
      const params = {
        countrycodes: 'eg',
        viewbox,
        bounded: '1',
        limit: job.limit,
      };
      if (job.amenity) params.amenity = job.amenity;
      else params.q = job.q;

      const items = await nominatimRequest('search', params);
      if (!Array.isArray(items)) continue;
      for (const item of items) {
        item._query = cleanSearch;
        const mapped = mapNominatimPlace(item, {
          userLat: lat,
          userLon: lon,
          district,
          city,
          requestedCategoryId: effectiveCategory,
          isFreeText: job.isFreeText,
        });
        if (!mapped) continue;
        const key = `${mapped.name.toLowerCase()}|${mapped.categoryId}`;
        if (seen.has(key)) continue;
        seen.add(key);
        results.push(mapped);
      }
    } catch (_err) {
      // Continue with remaining queries
    }
  }

  // Fallback: retry with wider radius (English keyword then Arabic free-text) when 0 structured hits
  if (cleanSearch && keywordMatch && results.length === 0) {
    const fallbackJobs = [];
    if (keywordMatch.amenity) {
      fallbackJobs.push({ amenity: keywordMatch.amenity, viewbox: buildViewbox(lat, lon, 0.08), isFreeText: false });
    }
    if (keywordMatch.q) {
      fallbackJobs.push({ q: keywordMatch.q, viewbox: buildViewbox(lat, lon, 0.08), isFreeText: false });
    }
    fallbackJobs.push({ q: cleanSearch, viewbox: buildViewbox(lat, lon, 0.08), isFreeText: true });

    for (const fjob of fallbackJobs) {
      if (results.length >= 5) break;
      try {
        const params = {
          countrycodes: 'eg',
          viewbox: fjob.viewbox,
          bounded: '1',
          limit: '15',
        };
        if (fjob.amenity) params.amenity = fjob.amenity;
        else params.q = fjob.q;

        const fallbackItems = await nominatimRequest('search', params);
        for (const item of Array.isArray(fallbackItems) ? fallbackItems : []) {
          item._query = cleanSearch;
          const mapped = mapNominatimPlace(item, {
            userLat: lat,
            userLon: lon,
            district,
            city,
            requestedCategoryId: effectiveCategory,
            isFreeText: fjob.isFreeText,
          });
          if (!mapped) continue;
          const key = `${mapped.name.toLowerCase()}|${mapped.categoryId}`;
          if (seen.has(key)) continue;
          seen.add(key);
          results.push(mapped);
        }
      } catch (_err) {
        // Continue trying next fallback
      }
    }
  }

  results.sort((a, b) => (a.distanceMeters ?? Infinity) - (b.distanceMeters ?? Infinity));
  return results.slice(0, Math.max(limit, 24));
}

/**
 * Reverse geocodes GPS coordinates into Arabic country / governorate / city / neighborhood.
 */
async function reverseGeocode(lat, lon) {
  if (!isValidCoordinates(lat, lon)) {
    throw new Error('إحداثيات الموقع غير صالحة');
  }
  const rLat = Number(Number(lat).toFixed(4));
  const rLon = Number(Number(lon).toFixed(4));
  const key = `rev:${rLat},${rLon}`;
  const cached = geocodeCache.get(key);
  if (cached) return { ...cached, cached: true };

  const data = await nominatimRequest('reverse', {
    lat: String(rLat),
    lon: String(rLon),
    zoom: '16',
  });

  const addr = data?.address || {};
  const country = addr.country || 'مصر';
  const governorate = addr.state || addr.governorate || addr.county || null;
  const city = addr.city || addr.town || addr.village || governorate || country;
  const neighborhood =
    addr.neighbourhood ||
    addr.suburb ||
    addr.quarter ||
    addr.city_district ||
    addr.town ||
    city;
  const displayName =
    neighborhood && governorate && neighborhood !== governorate
      ? `${neighborhood}، ${governorate}`
      : neighborhood && city && neighborhood !== city
      ? `${neighborhood}، ${city}`
      : governorate || city;

  const slug =
    'gps-' +
    crypto.createHash('md5').update(`${rLat.toFixed(3)}:${rLon.toFixed(3)}`).digest('hex').slice(0, 8);

  const result = {
    id: slug,
    country,
    governorate: governorate || city,
    city,
    district: neighborhood,
    neighborhood,
    displayName,
    fullAddress: data?.display_name || displayName,
    lat: rLat,
    lon: rLon,
    cached: false,
  };

  geocodeCache.set(key, result);
  return result;
}

/**
 * Searches any Egyptian city/district using OpenStreetMap Nominatim.
 */
async function searchEgyptianLocations(query) {
  const clean = (query || '').toString().trim();
  if (clean.length < 2) return [];

  const key = `loc:${clean.toLowerCase()}`;
  const cached = geocodeCache.get(key);
  if (cached) return cached;

  const items = await nominatimRequest('search', {
    q: `${clean} مصر`,
    countrycodes: 'eg',
    limit: '6',
  });

  const seen = new Set();
  const mapped = [];
  for (const item of Array.isArray(items) ? items : []) {
    const addr = item.address || {};
    const district = (
      addr.suburb ||
      addr.neighbourhood ||
      addr.quarter ||
      addr.city_district ||
      addr.town ||
      addr.city ||
      item.name ||
      clean
    ).trim();
    const city = (addr.city || addr.state || addr.county || 'مصر').trim();
    const displayName = district === city ? city : `${district}، ${city}`;
    if (seen.has(displayName)) continue;
    seen.add(displayName);

    const slug =
      'loc-' + crypto.createHash('md5').update(`${district}:${city}`).digest('hex').slice(0, 8);

    mapped.push({
      id: slug,
      country: addr.country || 'مصر',
      governorate: addr.state || city,
      city,
      district,
      displayName,
      lat: Number.parseFloat(item.lat),
      lon: Number.parseFloat(item.lon),
    });
  }

  geocodeCache.set(key, mapped);
  return mapped;
}

/**
 * Unified real-places search with:
 * - Provider priority: Google Places (if API key set) -> Overpass API -> Nominatim fallback
 * - Exact Haversine distance
 * - TTL caching (skip with refresh=true)
 * - Pagination (page, limit, total, hasMore)
 * - Zero fabricated data
 */
async function fetchLivePlaces({
  lat,
  lon,
  district = '',
  city = '',
  categoryId = '',
  search = '',
  radius = 2500,
  page = 1,
  limit = 6,
  refresh = false,
}) {
  if (!isValidCoordinates(lat, lon)) {
    return {
      places: [],
      source: 'none',
      cached: false,
      page: 1,
      limit,
      total: 0,
      hasMore: false,
      nextPage: null,
      providersTried: [],
    };
  }

  const rLat = Number(Number(lat).toFixed(3)); // ~110m cache bucket
  const rLon = Number(Number(lon).toFixed(3));
  const cleanCat = (categoryId || '').trim();
  const cleanSearch = (search || '').trim();
  const safeRadius = Math.min(Math.max(Number(radius) || 2500, 300), 10000);
  const safePage = Math.max(Number.parseInt(page, 10) || 1, 1);
  const safeLimit = Math.min(Math.max(Number.parseInt(limit, 10) || 6, 1), 30);

  const cacheKey = `places:${rLat},${rLon}|${safeRadius}|${cleanCat || 'all'}|${cleanSearch.toLowerCase()}`;
  let dataset = !refresh ? placesCache.get(cacheKey) : null;
  let cached = Boolean(dataset);

  if (!dataset) {
    const providersTried = [];
    let allPlaces = [];
    let source = 'none';

    // 1. Optional Google Places API (New) — best photos, ratings, reviews, hours
    if (isGooglePlacesEnabled()) {
      providersTried.push('google_places');
      try {
        const googleResults = await searchGooglePlaces({
          lat: Number(lat),
          lon: Number(lon),
          categoryId: cleanCat,
          search: cleanSearch,
          radius: safeRadius,
          maxResultCount: 20,
        });
        if (googleResults.length > 0) {
          allPlaces = googleResults;
          source = 'google_places';
        }
      } catch (_err) {
        // Gracefully fall through to OpenStreetMap
      }
    }

    // 2. Primary free OpenStreetMap Overpass API (when not free-text searching)
    if (allPlaces.length === 0 && !cleanSearch) {
      providersTried.push('overpass');
      try {
        const overpassResults = await searchOverpassPlaces({
          lat: Number(lat),
          lon: Number(lon),
          district,
          city,
          categoryId: cleanCat,
          radius: safeRadius,
          search: cleanSearch,
          maxResults: 60,
        });
        if (overpassResults.length > 0) {
          allPlaces = overpassResults;
          source = 'overpass';
        }
      } catch (_err) {
        // Gracefully fall through to Nominatim
      }
    }

    // 3. OpenStreetMap Nominatim bounded search (reliable fallback + free-text search)
    if (allPlaces.length === 0) {
      providersTried.push('nominatim');
      try {
        const nomResults = await searchNominatimPlaces({
          lat: Number(lat),
          lon: Number(lon),
          district,
          city,
          categoryId: cleanCat,
          search: cleanSearch,
          limit: 30,
        });
        if (nomResults.length > 0) {
          allPlaces = nomResults;
          source = 'nominatim';
        }
      } catch (_err) {
        // Leave empty — never return fake businesses
      }
    }

    // Enrich OSM places that have exact Wikipedia tags with real Wikimedia photos & summaries
    if (source !== 'google_places' && allPlaces.length > 0) {
      allPlaces = await enrichPlacesList(allPlaces, 8);
    }

    // Also merge matching already-saved nearby real places from db.places for fast Arabic search
    const dbPlaces = Array.isArray(getDb().places) ? getDb().places : [];
    const normSearch = normalizeSearchArabic(cleanSearch);
    const localMatches = dbPlaces
      .filter((p) => {
        if (!isValidCoordinates(p.lat, p.lon)) return false;
        const d = haversineMeters(Number(lat), Number(lon), Number(p.lat), Number(p.lon));
        if (d === null || d > Math.max(safeRadius * 2.5, 6000)) return false;
        if (cleanCat && cleanCat !== 'all' && p.categoryId !== cleanCat) return false;
        if (normSearch) {
          const hay = normalizeSearchArabic(
            `${p.name} ${p.categoryTitle || ''} ${p.subcategory || ''} ${p.address || ''} ${p.badgeText || ''}`
          );
          return hay.includes(normSearch);
        }
        return true;
      })
      .map((p) => {
        const d = haversineMeters(Number(lat), Number(lon), Number(p.lat), Number(p.lon));
        return { ...p, distanceMeters: d, distance: formatDistanceAr(d) };
      });

    if (cleanSearch && localMatches.length > 0) {
      allPlaces = [...allPlaces, ...localMatches];
      if (source === 'none') source = 'openstreetmap';
    } else if (allPlaces.length === 0 && localMatches.length > 0) {
      allPlaces = localMatches;
      source = 'openstreetmap';
    }

    // AI-assisted classification, structured detail organization, and duplicate removal
    const deduped = deduplicatePlaces(allPlaces);
    allPlaces = deduped.places;
    const duplicatesRemoved = deduped.duplicatesRemoved;

    // Enforce category filter strictly when user explicitly selected a category + search
    if (cleanCat && cleanCat !== 'all' && cleanSearch) {
      const catFiltered = allPlaces.filter((p) => p.categoryId === cleanCat);
      if (catFiltered.length > 0) {
        allPlaces = catFiltered;
      }
    }

    // Auto-preserve newly discovered OSM places & queue for background Google enrichment
    let autoRegistered = { added: 0, updated: 0, skipped: 0 };
    if (source !== 'google_places' && allPlaces.length > 0) {
      try {
        const agent = require('./enrichmentAgent');
        autoRegistered = agent.registerDiscoveredPlaces(allPlaces, { autoStart: true });
      } catch (_err) {
        // Non-fatal: keep returning live results
      }
    }

    // Attach persistent googlePlaceId link if already matched by the enrichment agent
    const dbRecords = getDb().enrichmentRecords || {};
    allPlaces = allPlaces.map((p) => {
      const rec = dbRecords[p.id];
      return rec?.googlePlaceId && !p.googlePlaceId
        ? { ...p, googlePlaceId: rec.googlePlaceId }
        : p;
    });

    // Index every fetched place for fast /api/places/:placeId detail lookups
    for (const p of allPlaces) {
      placeDetailsCache.set(p.id, p);
    }

    dataset = {
      allPlaces,
      source,
      providersTried,
      duplicatesRemoved,
      autoRegistered,
      fetchedAt: new Date().toISOString(),
    };

    if (allPlaces.length > 0) {
      placesCache.set(cacheKey, dataset);
    }
    cached = false;
  }

  // Always recalculate exact distance relative to the exact requested coords
  const total = dataset.allPlaces.length;
  const start = (safePage - 1) * safeLimit;
  const slice = dataset.allPlaces.slice(start, start + safeLimit).map((p) => {
    const d = haversineMeters(Number(lat), Number(lon), p.lat, p.lon);
    return {
      ...p,
      distanceMeters: d,
      distance: formatDistanceAr(d),
    };
  });

  const hasMore = start + safeLimit < total;

  return {
    places: slice,
    source: dataset.source,
    cached,
    providersTried: dataset.providersTried,
    duplicatesRemoved: dataset.duplicatesRemoved || 0,
    autoRegistered: dataset.autoRegistered || { added: 0, updated: 0, skipped: 0 },
    fetchedAt: dataset.fetchedAt,
    page: safePage,
    limit: safeLimit,
    total,
    hasMore,
    nextPage: hasMore ? safePage + 1 : null,
  };
}

async function resolvePlaceDetails(placeId, { userLat, userLon } = {}) {
  let place = placeDetailsCache.get(placeId);

  if (place && place.source === 'google_places' && place.googlePlaceId && (!place.reviews || place.reviews.length === 0)) {
    try {
      const enriched = await getGooglePlaceDetails(place.googlePlaceId, { userLat, userLon });
      if (enriched) {
        place = enriched;
        placeDetailsCache.set(placeId, enriched);
      }
    } catch (_err) {
      // Keep cached basic details
    }
  }

  if (place && place.wikipedia && (!place.hasRealPhoto || !place.description)) {
    const enriched = await enrichPlaceWithWikipedia(place);
    if (enriched) {
      place = enriched;
      placeDetailsCache.set(placeId, enriched);
    }
  }

  if (place && isValidCoordinates(userLat, userLon)) {
    const d = haversineMeters(Number(userLat), Number(userLon), place.lat, place.lon);
    return {
      ...place,
      distanceMeters: d,
      distance: formatDistanceAr(d),
    };
  }

  return place || null;
}

function getCacheStats() {
  return {
    googlePlacesConfigured: isGooglePlacesEnabled(),
    placesCache: placesCache.getStats(),
    geocodeCache: geocodeCache.getStats(),
    placeDetailsCache: placeDetailsCache.getStats(),
  };
}

/**
 * Generates dynamic Arabic welcome copy, daily tip, checklist, and local tips
 * for any Egyptian district (editorial guide content, NOT business data).
 */
function buildDynamicDistrictContent(district, city) {
  return {
    welcomeTitle: `أهلاً بيك في ${district}! 👋`,
    welcomeDescription: `علشان متتوهش في أول أيامك في ${district}، جمعنالك أهم الخطوات وأرقام الطوارئ وأماكن حقيقية قريبة منك ونصائح أهل المنطقة خطوة بخطوة.`,
    communityBadge: `دليل مجتمعي محدّث من سكان ${district}`,
    updatedAtLabel: 'محدث الآن',
    featuredGuideTitle: `أنا جديد هنا في ${district}`,
    featuredGuideDescription: `خريطة تفاعلية لأول ٧ أيام في ${district}: أقرب المواصلات، الصيدليات، المطاعم، البنوك، وأهم نصائح السكان.`,
    featuredUpdatedLabel: 'أماكن حقيقية محدثة',
    readTimeLabel: 'قراءة ٤ دقائق',
    dailyTipTitle: `نصيحة مغترب اليوم ب${district}`,
    dailyTipBody: `ابدأ باستكشاف أقرب صيدلية وسوبرماركت ومحطة مواصلات حول سكنك في ${district}، واحفظ الأماكن المهمة في المفضلة للوصول إليها بسرعة.`,
    defaultChecklist: [
      {
        id: `dyn-${district}-1`,
        order: 1,
        title: `حفظ أقرب محطة مواصلات في ${district}`,
        subtitle: `تعرف على خطوط المواصلات الرئيسية وأوقات الذروة للوصول من وإلى ${city}.`,
        category: 'transport',
      },
      {
        id: `dyn-${district}-2`,
        order: 2,
        title: `تحديد أقرب صيدلية ومستشفى 24 ساعة في ${district}`,
        subtitle: 'سجّل أرقام الصيدليات اللي بتعمل توصيل ليلي في منطقتك.',
        category: 'health',
      },
      {
        id: `dyn-${district}-3`,
        order: 3,
        title: `معرفة أقرب فرع اتصالات ومكتب بريد في ${district}`,
        subtitle: 'أنجز أوراقك وخط الإنترنت في الأيام الأولى لتسهيل يومك.',
        category: 'telecom',
      },
      {
        id: `dyn-${district}-4`,
        order: 4,
        title: `اكتشاف أقرب بنك وماكينة ATM في ${district}`,
        subtitle: 'اختر ماكينة قريبة وآمنة وتجنب الزحام في بداية الشهر.',
        category: 'finance',
      },
      {
        id: `dyn-${district}-5`,
        order: 5,
        title: `اختيار سوبرماركت ومحلات يومية موثوقة ب${district}`,
        subtitle: 'قارن الأسعار واختر أقرب مكان لمشترياتك الأساسية.',
        category: 'shopping',
      },
    ],
    defaultTips: [
      {
        id: `tip-dyn-1`,
        number: 1,
        title: `تعرّف على الشوارع الرئيسية في ${district}`,
        description: `امشِ في محيط سكنك أول يومين وحدد مواقع الصيدليات والسوبرماركت والمطاعم الأساسية في ${district} على الخريطة.`,
      },
      {
        id: `tip-dyn-2`,
        number: 2,
        title: `تجنّب أوقات الذروة عند التنقل داخل ${city}`,
        description: `خطّط لمشاويرك المهمة خارج ساعات الصباح المبكرة والمساء لتوفير الوقت والمجهود في شوارع ${district}.`,
      },
      {
        id: `tip-dyn-3`,
        number: 3,
        title: `احفظ الأماكن الحقيقية المهمة في مفضلتك`,
        description: `استخدم البحث والأقسام في الرئيسية لحفظ أقرب الأماكن ليك في ${district} والرجوع إليها وقت الحاجة.`,
      },
    ],
  };
}

module.exports = {
  fetchLivePlaces,
  reverseGeocode,
  searchEgyptianLocations,
  resolvePlaceDetails,
  getCacheStats,
  buildDynamicDistrictContent,
};
