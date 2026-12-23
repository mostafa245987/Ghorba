const { getDb, saveDb } = require('../config/db');
const { TTLCache } = require('./cache');
const {
  isGooglePlacesEnabled,
  searchGooglePlaceCandidates,
  getGooglePlaceDetails,
} = require('./googlePlaces');
const { selectBestMatch } = require('./placeMatcher');
const { searchEgyptianLocations, resolvePlaceDetails } = require('./placesApi');
const { enrichPlaceWithWikipedia } = require('./enrichment');
const { isValidCoordinates, haversineMeters, formatDistanceAr } = require('./geoUtils');
const { aiVerifyAmbiguousMatch } = require('./aiClassifier');

const MAX_RETRIES = 3;
const DEFAULT_DELAY_MS = Number(process.env.ENRICHMENT_DELAY_MS) || 350;
const GOOGLE_LIVE_CACHE_TTL_MS =
  Number(process.env.GOOGLE_LIVE_CACHE_TTL_MS) || 15 * 60 * 1000; // Short-lived display cache only

// Short-lived in-memory cache for restricted Google Places display content.
// NEVER persisted to data/db.json in compliance with Google Maps Platform ToS.
const googleLiveDisplayCache = new TTLCache({
  defaultTtlMs: GOOGLE_LIVE_CACHE_TTL_MS,
  maxEntries: 500,
});

const jobState = {
  running: false,
  stopRequested: false,
  startedAt: null,
  finishedAt: null,
  totalInRun: 0,
  processedInRun: 0,
  matchedInRun: 0,
  reviewInRun: 0,
  osmFallbackInRun: 0,
  errorsInRun: 0,
  currentPlaceId: null,
  currentPlaceName: null,
  lastError: null,
};

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function ensureEnrichmentStore(db) {
  if (!db.enrichmentRecords || typeof db.enrichmentRecords !== 'object') {
    db.enrichmentRecords = {};
  }
  return db.enrichmentRecords;
}

/**
 * Collects all unique existing places across the database (db.places + user.savedPlaces).
 * Never mutates restricted Google data into db.json.
 */
function collectAllDatabasePlaces(db) {
  const byId = new Map();

  for (const p of Array.isArray(db.places) ? db.places : []) {
    if (p && p.id && p.name) {
      byId.set(p.id, { ...p, _storageOrigin: 'db.places' });
    }
  }

  for (const u of Array.isArray(db.users) ? db.users : []) {
    for (const p of Array.isArray(u.savedPlaces) ? u.savedPlaces : []) {
      if (p && p.id && p.name && !byId.has(p.id)) {
        byId.set(p.id, { ...p, _storageOrigin: `users[${u.id}].savedPlaces` });
      }
    }
  }

  return Array.from(byId.values());
}

/**
 * Computes boolean availability flags + missing fields list WITHOUT storing restricted Google content.
 */
function computeAvailabilityFlags({ googlePlace = null, osmPlace = null } = {}) {
  const src = googlePlace || osmPlace || {};
  const availability = {
    hasPhotos: Boolean(
      (googlePlace && googlePlace.hasRealPhoto) || (osmPlace && osmPlace.hasRealPhoto)
    ),
    hasRating: Boolean(googlePlace && Number.isFinite(googlePlace.rating)),
    hasReviews: Boolean(
      googlePlace &&
        ((Number.isFinite(googlePlace.reviewsCount) && googlePlace.reviewsCount > 0) ||
          (Array.isArray(googlePlace.reviews) && googlePlace.reviews.length > 0))
    ),
    hasPhone: Boolean((googlePlace && googlePlace.phone) || (osmPlace && osmPlace.phone)),
    hasHours: Boolean(
      (googlePlace && googlePlace.openingHours) || (osmPlace && osmPlace.openingHours)
    ),
    hasWebsite: Boolean((googlePlace && googlePlace.website) || (osmPlace && osmPlace.website)),
    hasAddress: Boolean((googlePlace && googlePlace.address) || (osmPlace && osmPlace.address)),
  };

  const missingFields = [];
  if (!availability.hasPhotos) missingFields.push('photos');
  if (!availability.hasRating) missingFields.push('rating');
  if (!availability.hasReviews) missingFields.push('reviews');
  if (!availability.hasPhone) missingFields.push('phone');
  if (!availability.hasHours) missingFields.push('openingHours');
  if (!availability.hasWebsite) missingFields.push('website');
  if (!availability.hasAddress) missingFields.push('address');

  return { availability, missingFields };
}

function getOrInitRecord(db, place) {
  const store = ensureEnrichmentStore(db);
  if (!store[place.id]) {
    store[place.id] = {
      placeId: place.id,
      name: place.name,
      categoryId: place.categoryId || null,
      status: 'pending', // pending | processing | matched | manual_review | not_found | osm_only | error
      googlePlaceId: place.googlePlaceId || null,
      candidateGooglePlaceId: null,
      candidateName: null,
      candidateDistanceMeters: null,
      confidence: null,
      confidenceBreakdown: null,
      sourceUsed: null,
      availability: computeAvailabilityFlags({ osmPlace: place }).availability,
      missingFields: computeAvailabilityFlags({ osmPlace: place }).missingFields,
      verifiedByAdmin: false,
      verifiedAt: null,
      attempts: 0,
      lastCheckedAt: null,
      lastError: null,
    };
  }
  return store[place.id];
}

/**
 * Processes a single place:
 * 1) Attempts Google Places API (New) matching if GOOGLE_PLACES_API_KEY is configured.
 * 2) Applies confidence scoring (auto-match >= 0.78, manual_review >= 0.50, else no match).
 * 3) Falls back to OpenStreetMap / Wikipedia enrichment for independently usable info.
 * 4) Persists ONLY policy-compliant metadata + googlePlaceId (never restricted Google content).
 */
async function processSinglePlace(place, { persist = true } = {}) {
  const db = getDb();
  const record = getOrInitRecord(db, place);
  record.status = 'processing';
  record.attempts = (record.attempts || 0) + 1;
  record.lastError = null;
  record.lastCheckedAt = new Date().toISOString();

  if (persist) saveDb(db);

  try {
    let osmEnriched = place;
    if (place.wikipedia && (!place.hasRealPhoto || !place.description)) {
      osmEnriched = await enrichPlaceWithWikipedia(place);
    }

    // 1. Direct Google Place ID already linked (refresh availability flags + live cache)
    if (record.googlePlaceId && isGooglePlacesEnabled()) {
      const live = await getGooglePlaceDetails(record.googlePlaceId, {
        userLat: place.lat,
        userLon: place.lon,
      });
      if (live) {
        googleLiveDisplayCache.set(live.googlePlaceId, live);
        const { availability, missingFields } = computeAvailabilityFlags({
          googlePlace: live,
          osmPlace: osmEnriched,
        });
        record.status = 'matched';
        record.sourceUsed = 'google_places';
        record.availability = availability;
        record.missingFields = missingFields;
        record.lastCheckedAt = new Date().toISOString();
        if (persist) saveDb(db);
        return record;
      }
    }

    // 2. Search Google Places API (New) by name + address + GPS coords
    if (isGooglePlacesEnabled()) {
      let candidates = [];
      let attemptErr = null;

      for (let i = 0; i < MAX_RETRIES; i += 1) {
        try {
          candidates = await searchGooglePlaceCandidates({
            name: place.name,
            address: place.address || '',
            lat: place.lat,
            lon: place.lon,
            radius: 1500,
            maxResultCount: 5,
          });
          attemptErr = null;
          break;
        } catch (err) {
          attemptErr = err;
          if (err.status === 429 || err.status >= 500) {
            await sleep(800 * (i + 1));
            continue;
          }
          break;
        }
      }

      if (attemptErr) {
        throw attemptErr;
      }

      const matchResult = selectBestMatch(place, candidates);
      if (matchResult && matchResult.best) {
        const { candidate, score, decision, breakdown, distanceMeters } = matchResult.best;
        record.confidence = score;
        record.confidenceBreakdown = breakdown;
        record.candidateDistanceMeters = distanceMeters;

        if (decision === 'matched') {
          // Persist ONLY the Google Place ID + boolean availability flags (ToS compliant!)
          record.googlePlaceId = candidate.googlePlaceId;
          record.candidateGooglePlaceId = null;
          record.candidateName = null;
          record.status = 'matched';
          record.sourceUsed = 'google_places';

          // Fetch live details once into short-lived display cache to compute accurate availability flags
          let fullLive = candidate;
          try {
            const enrichedLive = await getGooglePlaceDetails(candidate.googlePlaceId, {
              userLat: place.lat,
              userLon: place.lon,
            });
            if (enrichedLive) fullLive = enrichedLive;
          } catch (_err) {
            // Keep search candidate for flags
          }
          googleLiveDisplayCache.set(candidate.googlePlaceId, fullLive);

          const { availability, missingFields } = computeAvailabilityFlags({
            googlePlace: fullLive,
            osmPlace: osmEnriched,
          });
          record.availability = availability;
          record.missingFields = missingFields;
          if (persist) saveDb(db);
          return record;
        }

        if (decision === 'manual_review') {
          // Optional AI disambiguation for borderline matches (when GEMINI_API_KEY is set)
          const aiVerdict = await aiVerifyAmbiguousMatch(place, candidate);
          if (aiVerdict && aiVerdict.samePlace === true && (aiVerdict.confidence || 0) >= 0.82) {
            record.googlePlaceId = candidate.googlePlaceId;
            record.candidateGooglePlaceId = null;
            record.candidateName = null;
            record.status = 'matched';
            record.sourceUsed = 'google_places';
            record.aiVerification = aiVerdict;

            let fullLive = candidate;
            try {
              const enrichedLive = await getGooglePlaceDetails(candidate.googlePlaceId, {
                userLat: place.lat,
                userLon: place.lon,
              });
              if (enrichedLive) fullLive = enrichedLive;
            } catch (_err) {
              // Keep candidate flags
            }
            googleLiveDisplayCache.set(candidate.googlePlaceId, fullLive);
            const { availability, missingFields } = computeAvailabilityFlags({
              googlePlace: fullLive,
              osmPlace: osmEnriched,
            });
            record.availability = availability;
            record.missingFields = missingFields;
            if (persist) saveDb(db);
            return record;
          }

          if (aiVerdict && aiVerdict.samePlace === false && (aiVerdict.confidence || 0) >= 0.8) {
            record.status = osmEnriched.osmId || osmEnriched.hasRealPhoto ? 'osm_only' : 'not_found';
            record.sourceUsed = osmEnriched.osmId ? 'openstreetmap' : 'none';
            record.aiVerification = aiVerdict;
            const { availability, missingFields } = computeAvailabilityFlags({ osmPlace: osmEnriched });
            record.availability = availability;
            record.missingFields = missingFields;
            if (persist) saveDb(db);
            return record;
          }

          record.status = 'manual_review';
          record.candidateGooglePlaceId = candidate.googlePlaceId;
          record.candidateName = candidate.name;
          record.aiVerification = aiVerdict || null;
          record.sourceUsed = osmEnriched.hasRealPhoto ? 'openstreetmap' : 'none';
          const { availability, missingFields } = computeAvailabilityFlags({
            osmPlace: osmEnriched,
          });
          record.availability = availability;
          record.missingFields = missingFields;
          if (persist) saveDb(db);
          return record;
        }
      }

      // Google enabled but no matching business found
      record.status = osmEnriched.osmId || osmEnriched.hasRealPhoto ? 'osm_only' : 'not_found';
      record.sourceUsed = osmEnriched.osmId ? 'openstreetmap' : 'none';
      const { availability, missingFields } = computeAvailabilityFlags({ osmPlace: osmEnriched });
      record.availability = availability;
      record.missingFields = missingFields;
      if (persist) saveDb(db);
      return record;
    }

    // 3. Google API key not configured -> use OpenStreetMap / Wikipedia independently
    if (osmEnriched.source === 'nominatim' || osmEnriched.source === 'overpass' || osmEnriched.osmId) {
      record.status = 'osm_only';
      record.sourceUsed = 'openstreetmap';
    } else if (place.lat && place.lon) {
      record.status = 'osm_only';
      record.sourceUsed = 'openstreetmap';
    } else {
      // Check if Nominatim can locate it
      await searchEgyptianLocations(place.name);
      record.status = 'not_found';
      record.sourceUsed = 'none';
    }

    const { availability, missingFields } = computeAvailabilityFlags({ osmPlace: osmEnriched });
    record.availability = availability;
    record.missingFields = missingFields;
    if (persist) saveDb(db);
    return record;
  } catch (err) {
    record.status = 'error';
    record.lastError = err.message || 'Unknown enrichment error';
    record.lastCheckedAt = new Date().toISOString();
    if (persist) saveDb(db);
    return record;
  }
}

/**
 * Starts controlled background batch processing across existing DB places.
 */
function startBackgroundEnrichment({
  batchSize = 10,
  delayMs = DEFAULT_DELAY_MS,
  onlyPending = true,
  forceReprocess = false,
  placeIds = null,
} = {}) {
  if (jobState.running) {
    return { started: false, reason: 'already_running', job: getJobStatus() };
  }

  const db = getDb();
  const allPlaces = collectAllDatabasePlaces(db);
  const store = ensureEnrichmentStore(db);

  // Sync any new DB places into enrichmentRecords as pending
  for (const place of allPlaces) {
    getOrInitRecord(db, place);
  }
  saveDb(db);

  let queue = allPlaces;
  if (Array.isArray(placeIds) && placeIds.length > 0) {
    const idSet = new Set(placeIds);
    queue = queue.filter((p) => idSet.has(p.id));
  } else if (!forceReprocess && onlyPending) {
    queue = queue.filter((p) => {
      const rec = store[p.id];
      return !rec || rec.status === 'pending' || rec.status === 'error';
    });
  }

  const safeBatch = Math.min(Math.max(Number(batchSize) || 10, 1), 100);
  const safeDelay = Math.min(Math.max(Number(delayMs) || DEFAULT_DELAY_MS, 50), 5000);
  const targetBatch = queue.slice(0, safeBatch);

  Object.assign(jobState, {
    running: true,
    stopRequested: false,
    startedAt: new Date().toISOString(),
    finishedAt: null,
    totalInRun: targetBatch.length,
    processedInRun: 0,
    matchedInRun: 0,
    reviewInRun: 0,
    osmFallbackInRun: 0,
    errorsInRun: 0,
    currentPlaceId: null,
    currentPlaceName: null,
    lastError: null,
  });

  // Fire-and-forget async background loop
  setImmediate(async () => {
    try {
      for (const place of targetBatch) {
        if (jobState.stopRequested) break;
        jobState.currentPlaceId = place.id;
        jobState.currentPlaceName = place.name;

        const rec = await processSinglePlace(place, { persist: true });
        jobState.processedInRun += 1;

        if (rec.status === 'matched') jobState.matchedInRun += 1;
        else if (rec.status === 'manual_review') jobState.reviewInRun += 1;
        else if (rec.status === 'osm_only') jobState.osmFallbackInRun += 1;
        else if (rec.status === 'error') {
          jobState.errorsInRun += 1;
          jobState.lastError = rec.lastError;
        }

        if (jobState.processedInRun < targetBatch.length && !jobState.stopRequested) {
          await sleep(safeDelay);
        }
      }
    } finally {
      jobState.running = false;
      jobState.currentPlaceId = null;
      jobState.currentPlaceName = null;
      jobState.finishedAt = new Date().toISOString();
    }
  });

  return {
    started: true,
    queuedCount: targetBatch.length,
    job: getJobStatus(),
  };
}

function stopBackgroundEnrichment() {
  if (!jobState.running) {
    return { stopped: false, reason: 'not_running', job: getJobStatus() };
  }
  jobState.stopRequested = true;
  return { stopped: true, job: getJobStatus() };
}

function getJobStatus() {
  return { ...jobState };
}

/**
 * Manual admin verification for uncertain Google matches.
 */
async function verifyManualMatch(placeId, { action, googlePlaceId } = {}) {
  const db = getDb();
  const allPlaces = collectAllDatabasePlaces(db);
  const place = allPlaces.find((p) => p.id === placeId);
  if (!place) return null;

  const rec = getOrInitRecord(db, place);

  if (action === 'approve') {
    const targetGoogleId = (googlePlaceId || rec.candidateGooglePlaceId || '').trim();
    if (!targetGoogleId) {
      throw new Error('لا يوجد googlePlaceId مرشح للموافقة عليه');
    }
    rec.googlePlaceId = targetGoogleId;
    rec.candidateGooglePlaceId = null;
    rec.candidateName = null;
    rec.status = 'matched';
    rec.sourceUsed = 'google_places';
    rec.verifiedByAdmin = true;
    rec.verifiedAt = new Date().toISOString();

    if (isGooglePlacesEnabled()) {
      try {
        const live = await getGooglePlaceDetails(targetGoogleId, {
          userLat: place.lat,
          userLon: place.lon,
        });
        if (live) {
          googleLiveDisplayCache.set(targetGoogleId, live);
          const { availability, missingFields } = computeAvailabilityFlags({
            googlePlace: live,
            osmPlace: place,
          });
          rec.availability = availability;
          rec.missingFields = missingFields;
        }
      } catch (_err) {
        // Keep approved Google Place ID even if live fetch temporarily fails
      }
    }
    saveDb(db);
    return rec;
  }

  if (action === 'reject') {
    rec.candidateGooglePlaceId = null;
    rec.candidateName = null;
    rec.status = place.osmId ? 'osm_only' : 'not_found';
    rec.sourceUsed = place.osmId ? 'openstreetmap' : 'none';
    rec.verifiedByAdmin = true;
    rec.verifiedAt = new Date().toISOString();
    saveDb(db);
    return rec;
  }

  throw new Error('الإجراء يجب أن يكون approve أو reject');
}

/**
 * Fetches live restricted Google Places data for a DB place using its persistent googlePlaceId.
 * Returned strictly for display with attributions & Google Maps URI — NEVER persisted to db.json.
 */
async function getLiveEnrichedDisplayData(placeId, { userLat, userLon } = {}) {
  const db = getDb();
  const allPlaces = collectAllDatabasePlaces(db);
  const place = allPlaces.find((p) => p.id === placeId);
  const rec = db.enrichmentRecords?.[placeId] || null;

  if (rec?.googlePlaceId && isGooglePlacesEnabled()) {
    let live = googleLiveDisplayCache.get(rec.googlePlaceId);
    if (!live) {
      live = await getGooglePlaceDetails(rec.googlePlaceId, {
        userLat: userLat ?? place?.lat,
        userLon: userLon ?? place?.lon,
      });
      if (live) {
        googleLiveDisplayCache.set(rec.googlePlaceId, live);
      }
    }
    if (live) {
      return {
        placeId,
        googlePlaceId: rec.googlePlaceId,
        policyCompliantStorage: 'id_only_live_fetched',
        attributionRequired: true,
        data: live,
      };
    }
  }

  const osmFallback = await resolvePlaceDetails(placeId, { userLat, userLon });
  let chosen = osmFallback || place;
  if (!chosen) return null;

  if (isValidCoordinates(userLat, userLon) && isValidCoordinates(chosen.lat, chosen.lon)) {
    const d = haversineMeters(Number(userLat), Number(userLon), Number(chosen.lat), Number(chosen.lon));
    chosen = { ...chosen, distanceMeters: d, distance: formatDistanceAr(d) };
  }

  return {
    placeId,
    googlePlaceId: rec?.googlePlaceId || null,
    policyCompliantStorage: 'osm_independent',
    attributionRequired: Boolean(chosen.photoSource),
    data: chosen,
  };
}

/**
 * Generates the Admin Enrichment Report across ALL existing DB places.
 */
function buildEnrichmentReport({ status = '', missing = '', page = 1, limit = 50 } = {}) {
  const db = getDb();
  const allPlaces = collectAllDatabasePlaces(db);
  const store = ensureEnrichmentStore(db);

  // Ensure every DB place appears in the report
  const items = allPlaces.map((place) => {
    const rec = getOrInitRecord(db, place);
    return {
      ...rec,
      storageOrigin: place._storageOrigin,
      lat: place.lat,
      lon: place.lon,
      address: place.address || null,
    };
  });

  const stats = {
    totalPlaces: items.length,
    totalProcessed: items.filter((r) => r.status !== 'pending').length,
    pending: items.filter((r) => r.status === 'pending').length,
    matched: items.filter((r) => r.status === 'matched').length,
    manualVerificationRequired: items.filter((r) => r.status === 'manual_review').length,
    osmOnly: items.filter((r) => r.status === 'osm_only').length,
    notFound: items.filter((r) => r.status === 'not_found').length,
    errors: items.filter((r) => r.status === 'error').length,
    withPhotos: items.filter((r) => r.availability?.hasPhotos).length,
    withRatings: items.filter((r) => r.availability?.hasRating).length,
    withReviews: items.filter((r) => r.availability?.hasReviews).length,
    withPhone: items.filter((r) => r.availability?.hasPhone).length,
    withHours: items.filter((r) => r.availability?.hasHours).length,
    withMissingInfo: items.filter((r) => (r.missingFields || []).length > 0).length,
  };

  let filtered = items;
  if (status) {
    filtered = filtered.filter((r) => r.status === status);
  }
  if (missing) {
    filtered = filtered.filter((r) => (r.missingFields || []).includes(missing));
  }

  const safePage = Math.max(Number.parseInt(page, 10) || 1, 1);
  const safeLimit = Math.min(Math.max(Number.parseInt(limit, 10) || 50, 1), 200);
  const start = (safePage - 1) * safeLimit;
  const pageItems = filtered.slice(start, start + safeLimit);

  return {
    googlePlacesConfigured: isGooglePlacesEnabled(),
    policyCompliance: {
      storedFields: ['googlePlaceId', 'status', 'confidence', 'availabilityFlags', 'missingFields', 'timestamps'],
      liveFetchedOnly: ['ratings', 'reviews', 'reviewAttributions', 'photos', 'photoAttributions', 'openingHours', 'phone', 'googleMapsUri'],
      liveCacheTtlMinutes: Math.round(GOOGLE_LIVE_CACHE_TTL_MS / 60000),
      liveCacheStats: googleLiveDisplayCache.getStats(),
    },
    job: getJobStatus(),
    stats,
    pagination: {
      page: safePage,
      limit: safeLimit,
      total: filtered.length,
      hasMore: start + safeLimit < filtered.length,
    },
    places: pageItems,
  };
}

/**
 * Automatically preserves newly discovered OpenStreetMap places (NEVER restricted Google content)
 * and queues them for background Google Places enrichment when configured.
 */
function registerDiscoveredPlaces(places = [], { autoStart = true } = {}) {
  if (!Array.isArray(places) || places.length === 0) {
    return { added: 0, updated: 0, skipped: 0 };
  }

  const db = getDb();
  if (!Array.isArray(db.places)) db.places = [];
  const store = ensureEnrichmentStore(db);

  const byId = new Map(db.places.map((p) => [p.id, p]));
  const byOsmId = new Map(db.places.filter((p) => p.osmId).map((p) => [p.osmId, p]));

  let added = 0;
  let updated = 0;
  let skipped = 0;
  const newlyAddedIds = [];

  for (const p of places) {
    if (!p || !p.id || !p.name) {
      skipped += 1;
      continue;
    }

    // Only persist independently sourced OpenStreetMap / Wikimedia info — NEVER restricted Google fields
    if (p.source === 'google_places') {
      skipped += 1;
      continue;
    }

    const existing = byId.get(p.id) || (p.osmId ? byOsmId.get(p.osmId) : null);
    const independentRecord = {
      id: existing ? existing.id : p.id,
      osmId: p.osmId || existing?.osmId || null,
      categoryId: p.categoryId || existing?.categoryId || 'essentials',
      categoryTitle: p.categoryTitle || existing?.categoryTitle || null,
      subcategory: p.subcategory || existing?.subcategory || null,
      badgeText: p.badgeText || existing?.badgeText || null,
      name: p.name,
      address: p.address || existing?.address || null,
      lat: Number(p.lat),
      lon: Number(p.lon),
      phone: p.phone || existing?.phone || null,
      website: p.website || existing?.website || null,
      openingHours: p.openingHours || existing?.openingHours || null,
      description: p.description || existing?.description || null,
      features: Array.isArray(p.features) && p.features.length ? p.features : existing?.features || [],
      operator: p.operator || existing?.operator || null,
      speciality: p.speciality || existing?.speciality || null,
      cuisine: p.cuisine || existing?.cuisine || null,
      religion: p.religion || existing?.religion || null,
      wikipedia: p.wikipedia || existing?.wikipedia || null,
      wikidata: p.wikidata || existing?.wikidata || null,
      imageUrl: p.hasRealPhoto && p.photoSource !== 'Google Maps' ? p.imageUrl : existing?.imageUrl || null,
      hasRealPhoto: Boolean(
        (p.hasRealPhoto && p.photoSource !== 'Google Maps') || existing?.hasRealPhoto
      ),
      photoSource:
        p.hasRealPhoto && p.photoSource !== 'Google Maps' ? p.photoSource : existing?.photoSource || null,
      source: p.source || existing?.source || 'openstreetmap',
      sourceLabel: p.sourceLabel || existing?.sourceLabel || 'OpenStreetMap',
      dataQualityScore: p.dataQualityScore ?? existing?.dataQualityScore ?? 0,
      discoveredAt: existing?.discoveredAt || new Date().toISOString(),
    };

    if (!existing) {
      db.places.push(independentRecord);
      byId.set(independentRecord.id, independentRecord);
      if (independentRecord.osmId) byOsmId.set(independentRecord.osmId, independentRecord);
      added += 1;
      newlyAddedIds.push(independentRecord.id);

      const rec = getOrInitRecord(db, independentRecord);
      const { availability, missingFields } = computeAvailabilityFlags({
        osmPlace: independentRecord,
      });
      rec.availability = availability;
      rec.missingFields = missingFields;
      if (!isGooglePlacesEnabled()) {
        rec.status = 'osm_only';
        rec.sourceUsed = 'openstreetmap';
        rec.lastCheckedAt = new Date().toISOString();
      }
    } else {
      Object.assign(existing, independentRecord);
      const rec = getOrInitRecord(db, existing);
      const { availability, missingFields } = computeAvailabilityFlags({
        osmPlace: existing,
      });
      if (!rec.googlePlaceId) {
        rec.availability = availability;
        rec.missingFields = missingFields;
      }
      updated += 1;
    }
  }

  if (added > 0 || updated > 0) {
    saveDb(db);
  }

  // Automatically trigger background Google enrichment for newly discovered places
  if (autoStart && isGooglePlacesEnabled() && newlyAddedIds.length > 0 && !jobState.running) {
    startBackgroundEnrichment({
      batchSize: Math.min(newlyAddedIds.length, 20),
      onlyPending: true,
      placeIds: newlyAddedIds,
    });
  }

  return { added, updated, skipped };
}

module.exports = {
  collectAllDatabasePlaces,
  registerDiscoveredPlaces,
  processSinglePlace,
  startBackgroundEnrichment,
  stopBackgroundEnrichment,
  getJobStatus,
  verifyManualMatch,
  getLiveEnrichedDisplayData,
  buildEnrichmentReport,
};
