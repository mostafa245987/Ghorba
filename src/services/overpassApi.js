const crypto = require('crypto');
const { CATEGORY_CONFIG, getCategoryConfig, inferCategoryFromOsmTags } = require('./categoryConfig');
const {
  haversineMeters,
  formatDistanceAr,
  extractValidImageUrl,
  normalizeUrl,
  formatOsmTagsAddress,
} = require('./geoUtils');
const { extractOsmDetails } = require('./enrichment');

const USER_AGENT =
  process.env.NOMINATIM_USER_AGENT || 'MoghtarebGuideApp/1.0 (contact@moghtareb.app)';

function getOverpassMirrors() {
  const custom = process.env.OVERPASS_URL ? [process.env.OVERPASS_URL.trim()] : [];
  const defaults = [
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass-api.de/api/interpreter',
  ];
  return [...new Set([...custom, ...defaults])];
}

function buildOverpassQuery({ lat, lon, radius, categoryId, maxResults }) {
  const safeRadius = Math.min(Math.max(Number(radius) || 2000, 300), 10000);
  const config = categoryId ? getCategoryConfig(categoryId) : null;

  let clauses;
  if (config) {
    clauses = config.overpassFilters;
  } else {
    clauses = [
      ...CATEGORY_CONFIG.health.overpassFilters,
      ...CATEGORY_CONFIG.food.overpassFilters,
      ...CATEGORY_CONFIG.essentials.overpassFilters,
      ...CATEGORY_CONFIG.banks.overpassFilters,
    ];
  }

  const expanded = clauses
    .map((c) =>
      c
        .replace(/\{R\}/g, String(safeRadius))
        .replace(/\{LAT\}/g, String(lat))
        .replace(/\{LON\}/g, String(lon))
    )
    .join('\n  ');

  const safeOutLimit = Math.min(Math.max(maxResults || 60, 10), 120);
  return `[out:json][timeout:8];(\n  ${expanded}\n);out center tags ${safeOutLimit};`;
}

function mapOverpassElement(el, { userLat, userLon, district, city, requestedCategoryId }) {
  const tags = el.tags || {};
  const name = (tags['name:ar'] || tags.name || tags['name:en'] || '').trim();
  if (!name) return null;

  const lat = Number.isFinite(el.lat) ? el.lat : el.center?.lat;
  const lon = Number.isFinite(el.lon) ? el.lon : el.center?.lon;
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;

  const categoryId = inferCategoryFromOsmTags(tags, requestedCategoryId);
  const catCfg = CATEGORY_CONFIG[categoryId];
  const distanceMeters = haversineMeters(userLat, userLon, lat, lon);
  const phone = tags.phone || tags['contact:phone'] || tags['contact:mobile'] || null;
  const website = normalizeUrl(tags.website || tags['contact:website'] || tags.url);
  const openingHours = tags.opening_hours || null;
  const imageUrl = extractValidImageUrl(tags);
  const address = formatOsmTagsAddress(tags, district, city);
  const osmDetails = extractOsmDetails(tags);

  const hash = crypto
    .createHash('md5')
    .update(`osm:${el.type}:${el.id}`)
    .digest('hex')
    .slice(0, 12);

  return {
    id: `osm-${hash}`,
    osmId: `${el.type}/${el.id}`,
    categoryId,
    categoryTitle: catCfg?.title || 'خدمات عامة',
    badgeText: catCfg?.badgeText || 'مكان قريب',
    name,
    address,
    lat,
    lon,
    distanceMeters,
    distance: formatDistanceAr(distanceMeters),
    phone,
    website,
    openingHours,
    rating: null, // OpenStreetMap does not provide user ratings — never fabricate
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
    source: 'overpass',
    sourceLabel: 'OpenStreetMap (Overpass)',
    description: tags.description || tags['description:ar'] || null,
  };
}

/**
 * Searches real places using OpenStreetMap Overpass API with mirror failover.
 */
async function searchOverpassPlaces({
  lat,
  lon,
  district = '',
  city = '',
  categoryId = '',
  radius = 2000,
  search = '',
  maxResults = 60,
}) {
  const query = buildOverpassQuery({ lat, lon, radius, categoryId, maxResults });
  const mirrors = getOverpassMirrors();
  const body = `data=${encodeURIComponent(query)}`;
  let lastError = null;

  for (const endpoint of mirrors) {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 4500);
    try {
      const res = await fetch(endpoint, {
        method: 'POST',
        headers: {
          'User-Agent': USER_AGENT,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body,
        signal: controller.signal,
      });

      if (!res.ok) {
        lastError = new Error(`Overpass HTTP ${res.status} (${endpoint})`);
        continue;
      }

      const json = await res.json();
      const elements = Array.isArray(json?.elements) ? json.elements : [];
      const needle = (search || '').toString().trim().toLowerCase();

      const mapped = [];
      const seen = new Set();
      for (const el of elements) {
        const place = mapOverpassElement(el, {
          userLat: lat,
          userLon: lon,
          district,
          city,
          requestedCategoryId: categoryId,
        });
        if (!place) continue;
        if (needle) {
          const hay = `${place.name} ${place.address || ''} ${place.categoryTitle}`.toLowerCase();
          if (!hay.includes(needle)) continue;
        }
        const dedupeKey = `${place.name.toLowerCase()}|${place.categoryId}`;
        if (seen.has(dedupeKey)) continue;
        seen.add(dedupeKey);
        mapped.push(place);
      }

      mapped.sort((a, b) => (a.distanceMeters ?? Infinity) - (b.distanceMeters ?? Infinity));
      return mapped;
    } catch (err) {
      lastError = err;
    } finally {
      clearTimeout(timeout);
    }
  }

  if (lastError) {
    throw lastError;
  }
  return [];
}

module.exports = {
  searchOverpassPlaces,
};
