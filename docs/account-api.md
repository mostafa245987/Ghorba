# Slice 1 account API

Use the [canonical server walkthrough](../backend/README.md#slice-1-development-walkthrough) and the [OpenAPI 3.1 contract](account.openapi.json). The API prefix is /api/v1. Existing /auth endpoints stay at the root.

## Contract

| Method and path | Request | Success |
| --- | --- | --- |
| GET /governorates | Optional q, 1–100 characters | 200 active locations |
| GET /governorates/{id}/neighborhoods | Active governorate ID | 200 active neighborhoods |
| GET /me | Bearer access token | 200 profile |
| PATCH /me | Any of fullName, email, governorateId, neighborhoodId | 200 updated profile |
| GET /me/addresses | Bearer access token | 200 addresses, default first |
| POST /me/addresses | Idempotency-Key header and address JSON | 201 address |
| PATCH /me/addresses/{id} | Nonempty subset of address fields except isDefault | 200 updated address |
| PUT /me/addresses/{id}/default | No body | 200 selected default |
| DELETE /me/addresses/{id} | No body | 204 empty response |

Locations are public so signup can use an active governorate name in the existing OTP challenge. All /me operations require the authenticated owner. The API infers that owner from the session. No role, verification, phone number or ownership edits are accepted. Clear neighborhoodId explicitly when changing governorate without a new neighborhood. Send null to clear an optional field. Collection responses contain an items array. IDs are positive decimal strings. Times use UTC ISO 8601. The pool keeps DECIMAL values as strings. Coordinates are paired JSON numbers, both null or both present. Longitude comes first inside the SRID 4326 geometry.

Example create body using IDs returned by the location endpoints

```json
{
  "governorateId": "1",
  "neighborhoodId": "1",
  "label": "Home",
  "streetDetails": "Synthetic address",
  "isDefault": true
}
```

Generate a unique random Idempotency-Key per logical create, reusing it only for an unchanged retry. Its scope is actor and operation. The transaction locks the owner before dependent records, clears an earlier default when requested and writes the new address and replay reference together. A retry returns the same ID with its current representation. A changed payload or a deleted replay target returns 409. Deleting a default leaves no default until one is chosen. A booking reference blocks deletion.

JSON input is bounded to 8 KiB, with a 180-request per minute per-IP limit for this local API. Configure one exact browser origin. Responses are no-store. Codes are returned as `{"error":{"code":"invalid_location"}}`. Expect 400 for invalid input, 401 for a rejected session, 403 for a forbidden origin or role, 404 for an inaccessible address, 409 for a conflict or address_in_use, 413 for excessive size, 415 for unsupported content type, 429 for throttling and 500 for an unexpected failure.

## Session and verification notes

Only an active session with an expired access credential signals X-Session-Expired=1. The controller joins concurrent refresh requests and retries the original request at most once. Revoked or disabled sessions clear local account state. A failed restore keeps the user behind a retry screen. Offline logout clears local credentials and warns that the server could not confirm revocation. No client can revoke a remote token while disconnected.

Run the root README checks plus the Android emulator flow below. The Node test suite initializes disposable MySQL from V001–V017. It covers protected profile fields, locality checks, active and inactive records, cross-account isolation, identical and conflicting concurrent creates, rollback after injected failure, simultaneous default changes, booking FK rejection and expiry signalling. Flutter tests use an injected HTTP client and test vault. They cover isolation, delayed responses, rotation, retry limits, logout failure, invalid forms and large RTL text.

1. Start node demo.js from backend. Leave it running through application restarts.
2. Start mobile/lib/main.dart with the debug API URL, choose Cairo and use a synthetic phone and name. Enter the local code privately.
3. Edit the name. Create an address in Maadi, edit it and make it the default.
4. Force-stop the .dev app and relaunch it. Verify saved profile and address values, then delete the address and confirm the empty state.
5. Log out and sign in again. Verify that the updated profile and deleted-address state persist. Test server revocation only in the disposable test harness.
6. Keep all credentials, one-time codes, terminal output containing codes and personal details out of screenshots and version control.

## Verification evidence

The Windows checkout was tested with Flutter 3.47.7, Dart 3.13.5, Node 26 and isolated MySQL 8. The fresh backend export passed 18 cases plus the parent test. Flutter analysis was clean. Twelve default tests passed and three live-mode widget cases were intentionally skipped there, then passed separately with GHORBA_API. The compact RTL checks used 320 logical pixels and 1.8× text. These Flutter tests use mocked HTTP. Android debug and Flutter web builds completed.

A separate headless, read-only API 37 emulator ran the debug app from lib/main.dart against server.js with a fresh disposable schema. Registration, profile edit, address creation, editing and default selection, process restart, refresh rotation, deletion, logout, login and forced server revocation were observed. One synthetic account remained after the second login. After a clean APK rebuild, a further login and restart rotated the refresh token again. With the server stopped, logout warned that remote revocation was unconfirmed. No server OTP, access credential or refresh credential belongs in screenshots.

The first clean Windows build attempted after failed plugin-link generation lacked the native registrant. The app displayed a storage error, blocking access. Resolving packages again, verifying Android registration and rebuilding fixed the issue. No production delivery, release signing, physical phone, native iOS or Windows desktop build was tested.
