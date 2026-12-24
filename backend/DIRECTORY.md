# Directory and local guide

Run `npm ci --ignore-scripts` and `node demo.js` in backend with the MySQL 8 tools configured as in [setup](README.md). The demo creates a disposable database, applies V001–V017 and listens on loopback only. From mobile run `flutter run -t lib/main.dart --dart-define=GHORBA_API=http://10.0.2.2:31985` on an Android emulator. Without the define the separate prototype runs. Use the existing-account tab. **Development only. Codes appear in the local server terminal. No SMS is sent.** These synthetic phone inputs select roles only in this disposable fixture. Public registration always creates a user.

| Input | Role | Walkthrough from Home |
|---|---|---|
| 01000000021 | Provider | Open إدارة خدماتي, choose the district, add description, fee and service. Save and edit. Only an approved owner can set availability. |
| 01000000022 | Admin | Review the latest revision and services under مراجعة مقدمي الخدمات. Supply a reason to approve, reject or suspend. |
| 01000000023 | User | Search by service, open a pin and save it. Complete a guide task. Restart the app with the same demo server running and check المفضلة and دليل البداية. |

Locations and listings here are synthetic. No emergency numbers are seeded. The interactive plot uses published coordinates, north up, local tangent-plane approximation and pan/zoom. It has no street tiles, directions or GPS tracking. Nearby results use MySQL spherical distances. Search or use the result cards to distinguish overlapping pins. Never enter home coordinates or personal information in public listing fields. The profile name for a provider is the public display name.

## HTTP contract

All paths below are relative to `/api/v1/directory`. Send the Phase 1 Bearer access token. IDs, prices and source versions are strings. Coordinates, distances and moderation revisions are numbers. Writes use JSON. Collections return `items`; paged results also have `next` (next offset or null). Invalid data returns 400, invalid session 401, role mismatch 403, missing or invisible item 404, stale version or revision 409 (reload before editing), oversized request 413 and rate limit 429. Errors use `error.code`.

* GET /centers and /categories return active governorate centers and V017 categories. Use the existing governorate neighborhoods endpoint for districts.
* GET /?governorateId=1&q=اصلاح&kind=provider&limit=20 returns approved active providers. Omit kind for mixed results or use place. Optional neighborhoodId, categoryId, availability (available, busy, offline), minRating (0–5), saved=1, offset (0–5000), limit (1–50), sort (rank, name, rating, distance). Distance requires lat, lon and radius in meters (1–50000). Example `/?governorateId=1&lat=30&lon=31&radius=5000&sort=distance`. Results use kind and ID for stable ties and marker identity. V007 normalized FULLTEXT required prefixes apply to up to six words, with scoped substring matching for one- and two-character tokens. Ratings are database values. Approval does not certify a criminal record.
* GET /items/provider/1 or /items/place/1 returns one visible record. PUT /saved/provider/1 or /saved/place/1 with `{"saved":true}` sets the signed-in account's choice. Send false to remove it.
* GET /guide?governorateId=1 with optional neighborhoodId returns up to 100 checklist items, 50 tips and 50 reference contacts. PUT /guide/1 with `{"done":true}` or false sets progress. Both progress and saves are repeatable.
* Provider GET /mine returns item or null. PUT /mine replaces only the authenticated listing and its active service set. Example create payload

```json
{"version":null,"governorateId":"1","neighborhoodId":"1","categoryId":"5","lat":30,"lon":31,"description":"خدمة تجريبية","fee":"25","availability":"offline","services":[{"name":"إصلاح","price":"50"}]}
```

Read IDs from the API. For edits send the returned version and existing service IDs to preserve them. Omitted services become inactive. Limit 20 active services. A public profile name change or listing write updates the search document atomically. V016 protects moderation metadata and prohibits resetting decisions to pending. Approval is provider-level and subsequent listing changes retain that status. The admin sees the latest version. There is no category activation column in V006, so the API validates membership and provider category kind.
* Admin GET /moderation?offset=0 returns 20 projected listings per page. PUT /moderation/1 accepts `{"revision":0,"version":"1","status":"approved","reason":"Synthetic review"}`. Allowed decisions are approved, rejected or suspended. Each transition resets availability to offline. V016 records the authenticated actor, reason and revision in both immutable journals.

Run `npm test` from backend. From mobile run `flutter analyze`, `flutter test` and `flutter test --dart-define=GHORBA_API=http://10.0.2.2:31985 test/onboarding_api_test.dart`. Widget HTTP is simulated. The backend suite uses actual HTTP and a fresh MySQL data directory.
