# Housing, roommates and monthly expenses

The [Phase 7 trace](../database/docs/PHASE7.md) maps FR-02 to V013 and FR-03 and FR-06 to V014. V016 reserves hidden housing for audited admin action. All existing migrations remain unchanged.

## Reproduce locally

Use the [disposable directory setup](DIRECTORY.md). Run `node demo.js` from backend with MySQL 8 and dependencies installed, then `flutter run -t lib/main.dart --dart-define=GHORBA_API=http://10.0.2.2:31985` from mobile on Android Emulator. Leave the demo server running through app restarts. The database disappears when the server exits. **Synthetic fixtures only. Development OTPs appear in the server terminal. No SMS is sent.**

Use existing-account mode with synthetic resident 01000000023. Open الرئيسية. السكن opens browse, saved homes and owner listings. Create a draft with a public title without digits or contact information, private address and notes, rent, dates and type. Publish it from إعلاناتي, open التفاصيل and save it. زملاء السكن opens a private-by-default profile. To match the second synthetic resident (01000000025), choose available for matching, a range overlapping 500–4000, quiet level 2–4 and a preference range including 3. Choose منظم for yourself and استيقاظ مبكر as a requirement. المصروفات opens the monthly summary, category totals and dated expense editor.

## API

Prefix `/api/v1/living`. All routes require a valid resident (user) Bearer session. Roles provider and admin receive 403. Invalid sessions receive 401, malformed data 400, missing or inaccessible objects 404 and stale versions or changed retries 409. Reload on conflict. JSON request bodies are limited to 16 KiB. Use string IDs, decimal EGP strings, ISO calendar dates and the exact version returned by the server for every update, status change or expense deletion. Lists take offset 0–5000, return up to 20 items and a nullable next offset. POST requires an Idempotency-Key of 1–128 URL-safe letters, digits, dot, colon, underscore or hyphen. Replay returns the original id even after deletion. A reused key with a different validated body conflicts. Account locks serialize writes, including retries. Versions advance at microsecond precision.

### Housing

* GET /housing?governorateId=1 with optional neighborhoodId, q, minRent, maxRent, furnishing, propertyType, on (date), saved=1 and sort (recent, rent, distance). For distance send lat, lon and radiusKm (1–100). Distances are rounded kilometers between the query origin and the neighborhood center. No owner coordinates are collected. Expiry uses UTC_DATE as in V013. Title-only normalized Arabic search excludes private notes, including from matching. V013's full-text column combines title and private notes, so this endpoint instead matches within visible titles. Public titles are user-authored. Never put a private address in the title.
* GET /housing/:id returns the public projection. GET /housing/mine includes private address, owner notes, status and version. PUT /housing/:id/saved with `{"saved":true}` or false sets personal saved state.
* POST /housing creates a draft. PUT /housing/:id replaces editable fields with the same payload plus version. Furnishing is unfurnished, partial or furnished. Property type is apartment, studio, room, shared_room or house.

```json
{"governorateId":"1","neighborhoodId":"1","title":"استوديو تجريبي","description":"ملاحظات خاصة","address":"عنوان افتراضي","rent":"1200.50","propertyType":"studio","furnishing":"partial","availableFrom":"2030-01-01","availableUntil":null}
```

* PUT /housing/:id/status takes status and version. Owner unpublish returns to draft. Published, rented and archived use the corresponding lowercase values. Archived and administratively hidden rows are locked. No destructive housing delete endpoint exists.

### Roommates

GET /options supplies tags and expense categories. GET /roommates/me returns item or null. PUT /roommates/me atomically replaces the profile and its two tag sets. Use null version for initial creation. Choices are private, paused or visible.

```json
{"governorateId":"1","neighborhoodId":"1","minimum":"500","maximum":"1800","quiet":3,"quietMin":1,"quietMax":5,"moveIn":"2030-01-01","visibility":"visible","self":["2"],"preferred":["1"],"version":null}
```

GET /roommates requires both profiles to be visible in the same governorate to produce a match. Budgets must intersect and quiet preferences must hold in both directions. Each required tag must appear among the other person's self tags. Same neighborhood comes first, then nearest move-in date and stable profile ID. Results expose the shared range, neighborhood, quiet level, date and self traits without identity, contact fields or a confidence score.

### Expenses

GET /expenses?month=2030-01 returns items, monthly total and categories from both V014 views. POST /expenses takes `{"categoryId":"1","amount":"10.25","expenseDate":"2030-01-09","notes":null}`. PUT /expenses/:id takes the same fields plus version. DELETE /expenses/:id takes a JSON object with version only. Amounts are positive DECIMAL(10,2) values. Totals stay decimal strings throughout.

## Verification

Run `npm test` in backend, then `flutter analyze`, `flutter test` and `flutter test --dart-define=GHORBA_API=http://10.0.2.2:31985 test/onboarding_api_test.dart` in mobile. Backend coverage includes real disposable HTTP/MySQL races, visibility and transaction rollback. Flutter tests use simulated HTTP and check stale replies and compact Arabic RTL layout. No external housing or contact dataset is included.

### Local Android evidence

The external review folder `ghorba-phase3` alongside the checkout holds the numbered PNGs. These show only disposable test data.

| Captures | Observed flow |
|---|---|
| 01-home, 02-draft, 03-published, 04-detail, 05-saved | Resident entry points, draft and publication, title search, public details without private notes, personal saved list |
| 06-optin, 07-match | Explicit visibility with a reciprocal synthetic peer and shared budget |
| 08-month, 09-created, 10-edited, 11-delete, 12-deleted | EGP 0.00, 120.35, 2120.35, 2120.50 before deleting the second expense and 2120.35 after deletion |
| 13-restored, 14-restored-saved, 15-restored-match | Same total, saved home and match after a force-stop and relaunch with one refresh rotation |

The walkthrough used Android API 37, the Flutter debug entry point and a loopback Express server using a disposable MySQL 8 database. The peer was seeded. HTTP tests separately exercised both directions and negative cases.
