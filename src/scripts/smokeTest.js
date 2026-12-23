const assert = require('assert');
const http = require('http');
const { initDb } = require('../config/db');
const { createApp } = require('../app');
const { haversineMeters, formatDistanceAr } = require('../services/geoUtils');
const { scoreCandidateMatch } = require('../services/placeMatcher');
const { classifyAndOrganizePlace, deduplicatePlaces } = require('../services/aiClassifier');
const { registerDiscoveredPlaces } = require('../services/enrichmentAgent');

process.env.NODE_ENV = 'test';

async function request(baseUrl, path, { method = 'GET', body, headers = {} } = {}) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: { 'Content-Type': 'application/json', ...headers },
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json();
  return { status: res.status, headers: res.headers, data };
}

async function run() {
  initDb({ forceReset: true });
  const app = createApp();
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}`;

  try {
    // 1. Health & rate-limit headers
    const health = await request(baseUrl, '/api/health');
    assert.strictEqual(health.status, 200);
    assert.ok(health.headers.get('x-ratelimit-limit'));

    // 2. All 11 requested categories present & zero mock places
    const cats = await request(baseUrl, '/api/categories');
    assert.strictEqual(cats.status, 200);
    const catIds = cats.data.data.map((c) => c.id);
    for (const expected of [
      'transport', 'food', 'health', 'banks', 'housing', 'essentials',
      'religious', 'government', 'shopping', 'maintenance', 'education',
    ]) {
      assert.ok(catIds.includes(expected), `Missing category: ${expected}`);
    }

    const db = initDb();
    assert.strictEqual(db.places.length, 0, 'Mock places should be removed');

    // 3. HomeScreen returns no technicians & has providers metadata
    const home = await request(baseUrl, '/api/home?live=false');
    assert.strictEqual(home.status, 200);
    assert.strictEqual(home.data.data.trustedTechnicians, undefined);
    assert.ok(home.data.data.providers);
    assert.ok(home.data.data.nearbyPlacesMeta);

    // 4. Photo proxy security validation
    const badPhoto = await request(baseUrl, '/api/places/photo?ref=../../secret');
    assert.strictEqual(badPhoto.status, 400);

    // 5. Invalid GPS coordinates rejected
    const badGps = await request(baseUrl, '/api/users/location', {
      method: 'PUT',
      body: { lat: 999, lon: 31.2 },
    });
    assert.strictEqual(badGps.status, 400);

    // 6. Places cache status endpoint
    const status = await request(baseUrl, '/api/places/status');
    assert.strictEqual(status.status, 200);
    assert.strictEqual(typeof status.data.data.googlePlacesConfigured, 'boolean');

    // 7. Haversine distance accuracy sanity check (Maadi to Tahrir Square ~9-10 km)
    const dist = haversineMeters(29.9602, 31.2569, 30.0444, 31.2357);
    assert.ok(dist > 8500 && dist < 10500, `Unexpected distance: ${dist}`);
    assert.ok(formatDistanceAr(dist).includes('كم'));

    // 8. Dynamic location switching updates both Home and Guide titles/tips
    const switchLoc = await request(baseUrl, '/api/users/location', {
      method: 'PUT',
      body: { governorateId: 'dokki-giza' },
    });
    assert.strictEqual(switchLoc.status, 200);

    const dokkiGuide = await request(baseUrl, '/api/governorates/current/guide');
    assert.ok(dokkiGuide.data.data.welcomeCard.title.includes('الدقي'));
    assert.ok(dokkiGuide.data.data.tipsSection.title.includes('الدقي'));

    // 9. Bookmark real place & verify details returns accurate recalculated distance
    const bm = await request(baseUrl, '/api/places/osm-test-1/bookmark', {
      method: 'POST',
      body: {
        name: 'صيدلية تجريبية للاختبار',
        address: 'شارع التحرير، الدقي',
        categoryId: 'health',
        lat: 30.0385,
        lon: 31.2121,
        phone: null,
        rating: null,
      },
    });
    assert.strictEqual(bm.status, 200);
    assert.strictEqual(bm.data.data.isSaved, true);

    const details = await request(baseUrl, '/api/places/osm-test-1?lat=30.0400&lon=31.2121');
    assert.strictEqual(details.status, 200);
    assert.strictEqual(details.data.data.rating, null); // Never fabricated
    assert.ok(details.data.data.distanceMeters > 100 && details.data.data.distanceMeters < 250);

    const favs = await request(baseUrl, '/api/users/favorites');
    assert.ok(favs.data.data.savedPlaces.some((p) => p.id === 'osm-test-1'));

    // 10. Place matcher confidence scoring checks
    const exactMatch = scoreCandidateMatch(
      { name: 'صيدلية العزبي', address: 'شارع 9 المعادي', categoryId: 'health', lat: 29.9602, lon: 31.2569 },
      { name: 'El Ezaby Pharmacy العزبي', address: 'Street 9, Maadi', categoryId: 'health', primaryType: 'pharmacy', lat: 29.9603, lon: 31.2570 }
    );
    assert.strictEqual(exactMatch.decision, 'matched');
    assert.ok(exactMatch.score >= 0.78, `Expected auto match, got ${exactMatch.score}`);

    const wrongBusiness = scoreCandidateMatch(
      { name: 'صيدلية العزبي', address: 'المعادي', categoryId: 'health', lat: 29.9602, lon: 31.2569 },
      { name: 'مطعم أبو شقرة', address: 'وسط البلد', categoryId: 'food', primaryType: 'restaurant', lat: 30.0444, lon: 31.2357 }
    );
    assert.strictEqual(wrongBusiness.decision, 'no_match');

    // 11. Admin Enrichment Agent report, single-place process, and ToS storage compliance
    const report1 = await request(baseUrl, '/api/admin/enrichment/report');
    assert.strictEqual(report1.status, 200);
    assert.ok(report1.data.data.stats.totalPlaces >= 1);
    assert.ok(report1.data.data.policyCompliance.storedFields.includes('googlePlaceId'));

    const procOne = await request(baseUrl, '/api/admin/enrichment/places/osm-test-1/process', {
      method: 'POST',
    });
    assert.strictEqual(procOne.status, 200);
    assert.strictEqual(procOne.data.data.status, 'osm_only'); // no Google key in test env
    assert.ok(Array.isArray(procOne.data.data.missingFields));
    assert.strictEqual(procOne.data.data.rating, undefined, 'Must not store Google ratings in DB');

    // 12. Manual verification approve/reject flow
    const approve = await request(baseUrl, '/api/admin/enrichment/places/osm-test-1/verify', {
      method: 'POST',
      body: { action: 'approve', googlePlaceId: 'ChIJTestPlaceId123' },
    });
    assert.strictEqual(approve.status, 200);
    assert.strictEqual(approve.data.data.googlePlaceId, 'ChIJTestPlaceId123');
    assert.strictEqual(approve.data.data.verifiedByAdmin, true);

    const reject = await request(baseUrl, '/api/admin/enrichment/places/osm-test-1/verify', {
      method: 'POST',
      body: { action: 'reject' },
    });
    assert.strictEqual(reject.status, 200);

    // 13. Google bookmark ToS check: restricted fields (rating/reviews/imageUrl) NOT stored in db.json
    const gbm = await request(baseUrl, '/api/places/gpl-fake-id/bookmark', {
      method: 'POST',
      body: {
        name: 'Test Google Place',
        googlePlaceId: 'fake-id',
        categoryId: 'food',
        lat: 30.0,
        lon: 31.2,
        rating: 4.9,
        reviews: [{ author: 'Alice', text: 'Great!' }],
        imageUrl: '/api/places/photo?ref=places/abc/photos/xyz',
        source: 'google_places',
      },
    });
    assert.strictEqual(gbm.status, 200);
    const savedGoogleRef = initDb().users[0].savedPlaces.find((p) => p.id === 'gpl-fake-id');
    assert.strictEqual(savedGoogleRef.googlePlaceId, 'fake-id');
    assert.strictEqual(savedGoogleRef.rating, undefined, 'Google rating must not be persisted');
    assert.strictEqual(savedGoogleRef.reviews, undefined, 'Google reviews must not be persisted');
    assert.strictEqual(savedGoogleRef.imageUrl, undefined, 'Google photo URL must not be persisted');

    // 14. AI classification, organizedDetails & duplicate removal check
    const dedup = deduplicatePlaces([
      {
        id: 'osm-d1',
        osmId: 'node/1',
        name: 'صيدلية سيف',
        categoryId: 'health',
        lat: 29.9602,
        lon: 31.2569,
        phone: null,
        address: 'المعادي',
      },
      {
        id: 'osm-d2',
        osmId: 'way/2',
        name: 'صيدلية سيف',
        categoryId: 'health',
        lat: 29.9603,
        lon: 31.2570,
        phone: '19199',
        openingHours: '24/7',
        address: 'شارع 9، المعادي',
      },
    ]);
    assert.strictEqual(dedup.places.length, 1, 'Expected nearby duplicate to be merged');
    assert.strictEqual(dedup.duplicatesRemoved, 1);
    assert.strictEqual(dedup.places[0].subcategory, 'صيدلية');
    assert.strictEqual(dedup.places[0].phone, '19199', 'Merge should retain richest verified field');
    assert.ok(dedup.places[0].dataQualityScore > 0);
    assert.ok(Array.isArray(dedup.places[0].organizedDetails));

    // 15. Auto-register discovered OSM places preserves independent data without duplicates
    const reg1 = registerDiscoveredPlaces(dedup.places, { autoStart: false });
    assert.strictEqual(reg1.added, 1);
    const reg2 = registerDiscoveredPlaces(dedup.places, { autoStart: false });
    assert.strictEqual(reg2.added, 0);
    assert.strictEqual(reg2.updated, 1);

    // Restore clean seed
    initDb({ forceReset: true });
    console.log('✅ All 15 AI enrichment, deduplication & ToS compliance checks passed!');
  } finally {
    server.close();
  }
}

run().catch((err) => {
  console.error('❌ Test failed:', err);
  process.exit(1);
});
