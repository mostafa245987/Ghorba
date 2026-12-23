const { CATEGORY_CONFIG, getCategoryConfig, inferCategoryFromText } = require('./categoryConfig');
const { haversineMeters, formatDistanceAr, normalizeUrl } = require('./geoUtils');

const GOOGLE_API_BASE = 'https://places.googleapis.com/v1';

function getApiKey() {
  return (process.env.GOOGLE_PLACES_API_KEY || '').trim();
}

function isGooglePlacesEnabled() {
  return Boolean(getApiKey());
}

function buildPhotoProxyUrl(photoName, maxWidth = 600) {
  if (!photoName) return null;
  return `/api/places/photo?ref=${encodeURIComponent(photoName)}&maxWidth=${maxWidth}`;
}

function mapAuthorAttributions(list) {
  if (!Array.isArray(list)) return [];
  return list.slice(0, 3).map((a) => ({
    displayName: a?.displayName || null,
    uri: normalizeUrl(a?.uri),
    photoUri: normalizeUrl(a?.photoUri),
  }));
}

function mapGooglePlace(item, { userLat, userLon, requestedCategoryId } = {}) {
  const lat = item.location?.latitude;
  const lon = item.location?.longitude;
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;

  const primaryType = item.primaryType || (item.types && item.types[0]) || '';
  const categoryId = inferCategoryFromText(primaryType, requestedCategoryId);
  const catCfg = CATEGORY_CONFIG[categoryId];
  const distanceMeters = haversineMeters(userLat, userLon, lat, lon);

  const photos = Array.isArray(item.photos)
    ? item.photos.slice(0, 5).map((ph) => ({
        name: ph.name || null,
        url: buildPhotoProxyUrl(ph.name, 600),
        widthPx: ph.widthPx || null,
        heightPx: ph.heightPx || null,
        authorAttributions: mapAuthorAttributions(ph.authorAttributions),
      }))
    : [];

  const firstPhoto = photos[0] || null;
  const hoursArr = item.regularOpeningHours?.weekdayDescriptions;
  const openingHours = Array.isArray(hoursArr) && hoursArr.length ? hoursArr.join(' | ') : null;

  return {
    id: `gpl-${item.id}`,
    googlePlaceId: item.id,
    googleMapsUri: normalizeUrl(item.googleMapsUri),
    categoryId,
    categoryTitle: catCfg?.title || 'خدمات عامة',
    badgeText: catCfg?.badgeText || 'مكان قريب',
    primaryType: primaryType || null,
    types: Array.isArray(item.types) ? item.types : [],
    name: item.displayName?.text || '',
    address: item.formattedAddress || null,
    lat,
    lon,
    distanceMeters,
    distance: formatDistanceAr(distanceMeters),
    phone: item.internationalPhoneNumber || item.nationalPhoneNumber || null,
    website: normalizeUrl(item.websiteUri),
    openingHours,
    rating: Number.isFinite(item.rating) ? item.rating : null,
    reviewsCount: Number.isFinite(item.userRatingCount) ? item.userRatingCount : null,
    reviews: Array.isArray(item.reviews)
      ? item.reviews.slice(0, 5).map((r) => ({
          author: r.authorAttribution?.displayName || null,
          authorUri: normalizeUrl(r.authorAttribution?.uri),
          authorPhotoUri: normalizeUrl(r.authorAttribution?.photoUri),
          rating: Number.isFinite(r.rating) ? r.rating : null,
          text: r.text?.text || null,
          relativeTime: r.relativePublishTimeDescription || null,
          googleMapsUri: normalizeUrl(r.googleMapsUri),
        }))
      : [],
    photos,
    imageUrl: firstPhoto ? firstPhoto.url : null,
    photoAttributions: firstPhoto ? firstPhoto.authorAttributions : [],
    hasRealPhoto: Boolean(firstPhoto && firstPhoto.url),
    photoSource: firstPhoto ? 'Google Maps' : null,
    source: 'google_places',
    sourceLabel: 'Google Maps / Places',
    attributionRequired: true,
    policyMode: 'live_display_only', // Do not persist restricted Google content permanently
    description: item.editorialSummary?.text || null,
  };
}

const NEARBY_FIELD_MASK = [
  'places.id',
  'places.displayName',
  'places.formattedAddress',
  'places.location',
  'places.primaryType',
  'places.types',
  'places.googleMapsUri',
  'places.rating',
  'places.userRatingCount',
  'places.nationalPhoneNumber',
  'places.internationalPhoneNumber',
  'places.websiteUri',
  'places.regularOpeningHours.weekdayDescriptions',
  'places.photos.name',
  'places.photos.widthPx',
  'places.photos.heightPx',
  'places.photos.authorAttributions',
  'places.editorialSummary',
].join(',');

/**
 * Searches real places using Google Places API (New) when GOOGLE_PLACES_API_KEY is set.
 * Keys remain strictly server-side; photos are served via /api/places/photo proxy.
 */
async function searchGooglePlaces({
  lat,
  lon,
  categoryId = '',
  search = '',
  radius = 2500,
  maxResultCount = 20,
}) {
  const apiKey = getApiKey();
  if (!apiKey) return [];

  const safeRadius = Math.min(Math.max(Number(radius) || 2500, 300), 15000);
  const safeMax = Math.min(Math.max(Number(maxResultCount) || 20, 1), 20);
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 8000);

  try {
    let url;
    let payload;

    if (search && search.trim()) {
      url = `${GOOGLE_API_BASE}/places:searchText`;
      payload = {
        textQuery: search.trim(),
        languageCode: 'ar',
        regionCode: 'EG',
        maxResultCount: safeMax,
        locationBias: {
          circle: { center: { latitude: lat, longitude: lon }, radius: safeRadius },
        },
      };
    } else {
      const catCfg = categoryId ? getCategoryConfig(categoryId) : null;
      const includedTypes = catCfg
        ? catCfg.googleTypes
        : ['restaurant', 'cafe', 'pharmacy', 'hospital', 'supermarket', 'bank'];

      url = `${GOOGLE_API_BASE}/places:searchNearby`;
      payload = {
        includedTypes,
        languageCode: 'ar',
        regionCode: 'EG',
        maxResultCount: safeMax,
        locationRestriction: {
          circle: { center: { latitude: lat, longitude: lon }, radius: safeRadius },
        },
      };
    }

    const res = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': apiKey,
        'X-Goog-FieldMask': NEARBY_FIELD_MASK,
      },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });

    if (!res.ok) {
      const errText = await res.text();
      const err = new Error(`Google Places HTTP ${res.status}: ${errText.slice(0, 160)}`);
      err.status = res.status;
      throw err;
    }

    const json = await res.json();
    const items = Array.isArray(json.places) ? json.places : [];
    const mapped = items
      .map((item) => mapGooglePlace(item, { userLat: lat, userLon: lon, requestedCategoryId: categoryId }))
      .filter((p) => p && p.name);

    mapped.sort((a, b) => (a.distanceMeters ?? Infinity) - (b.distanceMeters ?? Infinity));
    return mapped;
  } finally {
    clearTimeout(timeout);
  }
}

/**
 * Searches Google Places candidates for matching an existing DB place.
 */
async function searchGooglePlaceCandidates({
  name,
  address = '',
  lat,
  lon,
  radius = 1500,
  maxResultCount = 5,
}) {
  const queryParts = [name, address].filter((v) => v && String(v).trim());
  const textQuery = queryParts.join(', ');
  if (!textQuery) return [];
  return searchGooglePlaces({
    lat: Number(lat),
    lon: Number(lon),
    search: textQuery,
    radius,
    maxResultCount,
  });
}

/**
 * Fetches live restricted details by persistent Google Place ID for display only.
 */
async function getGooglePlaceDetails(googlePlaceId, { userLat, userLon } = {}) {
  const apiKey = getApiKey();
  if (!apiKey || !googlePlaceId) return null;

  const fieldMask = [
    'id',
    'displayName',
    'formattedAddress',
    'location',
    'primaryType',
    'types',
    'googleMapsUri',
    'rating',
    'userRatingCount',
    'reviews',
    'nationalPhoneNumber',
    'internationalPhoneNumber',
    'websiteUri',
    'regularOpeningHours.weekdayDescriptions',
    'photos.name',
    'photos.widthPx',
    'photos.heightPx',
    'photos.authorAttributions',
    'editorialSummary',
  ].join(',');

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 8000);
  try {
    const res = await fetch(
      `${GOOGLE_API_BASE}/places/${encodeURIComponent(googlePlaceId)}?languageCode=ar`,
      {
        headers: {
          'X-Goog-Api-Key': apiKey,
          'X-Goog-FieldMask': fieldMask,
        },
        signal: controller.signal,
      }
    );

    if (!res.ok) {
      if (res.status === 404) return null;
      const err = new Error(`Google Place Details HTTP ${res.status}`);
      err.status = res.status;
      throw err;
    }
    const item = await res.json();
    return mapGooglePlace(item, { userLat, userLon });
  } finally {
    clearTimeout(timeout);
  }
}

/**
 * Proxies Google Places Photos so the API key is never exposed to clients.
 */
async function fetchGooglePhotoStream(photoRef, maxWidthPx = 600) {
  const apiKey = getApiKey();
  if (!apiKey) {
    throw new Error('Google Places API key is not configured');
  }
  const safeWidth = Math.min(Math.max(Number(maxWidthPx) || 600, 100), 1600);
  const url = `${GOOGLE_API_BASE}/${photoRef}/media?maxWidthPx=${safeWidth}`;
  const res = await fetch(url, {
    headers: { 'X-Goog-Api-Key': apiKey },
    redirect: 'follow',
  });
  return res;
}

module.exports = {
  isGooglePlacesEnabled,
  searchGooglePlaces,
  searchGooglePlaceCandidates,
  getGooglePlaceDetails,
  fetchGooglePhotoStream,
};
