# Ghorba onboarding

**Development only. Local OTPs appear in the private server terminal; optional Gmail OTP is explicitly opt-in. No SMS is sent.**

Use synthetic data and a disposable local MySQL database. The server binds to loopback and prints each short-lived test code to its private terminal. Never forward that terminal or retain its output. This adapter rejects non-development mode.

## Slice 1 development walkthrough

Use the [account API reference](../docs/account-api.md) and [OpenAPI definition](../docs/account.openapi.json). The canonical server is backend/server.js. Alternative/legacy servers (the root src server and the old standalone bookings.routes.js/community.routes.js/db.js files, where present) are not part of this flow. Booking, tracking and simulated payments are documented in [BOOKING.md](BOOKING.md); community and safety in [COMMUNITY.md](COMMUNITY.md).

From backend run `npm ci --ignore-scripts`, then `node demo.js` in a private terminal with local MySQL 8 binaries installed. This starts a new disposable schema, applies V001–V019, adds synthetic Cairo/Maadi fixtures plus a synthetic approved provider with services, slots and resident addresses, and launches server.js on loopback port 31985. Never use real names or phone numbers. Stop with Ctrl+C. Keep the process running while restarting the mobile app. The temporary database is discarded on shutdown.

From mobile on Windows run `./tool/prepare-android.ps1` to resolve dependencies and check native plugin registration, then `flutter run -d <emulator-id> -t lib/main.dart --dart-define=GHORBA_API=http://10.0.2.2:31985`. Chrome can use `http://127.0.0.1:31985` with localhost port 7357. Android debug uses a separate .dev app ID and a local-only cleartext allowlist. Release disables cleartext. No production delivery or real SMS is configured.

## Verify a fresh branch

Use Windows with Node 24+ (tested on 26), npm, Flutter with Dart 3.13.5 or later in the 3.x line, and MySQL Server 8.0 including mysql.exe and mysqld.exe. From the Git root in PowerShell run

```powershell
cd backend
npm.cmd ci --ignore-scripts
# Set MYSQL_BIN to your MySQL bin directory if installed elsewhere.
npm.cmd test
cd ../mobile
flutter pub get
flutter test --dart-define=GHORBA_API=http://127.0.0.1:3000
```

The Node tests create a temporary server, random credentials and schema, apply all 19 migrations and clean up. They include an HTTP test of server.js. The Flutter test uses a simulated HTTP client. Run these tests in the [complete mobile project](../mobile/). The [team setup notes](../docs/setup.md) cover the default mock workflow.

## Local API setup

Use a fresh empty development schema such as ghorba_dev. With Git Bash and mysql on PATH, run from the repository root with an authorized local migration account

```bash
set -o pipefail
bash database/emit.sh apply | mysql --default-character-set=utf8mb4 -h127.0.0.1 -u "$MIGRATION_USER" -p ghorba_dev
```

The emitter supplies the file checksums. Keep database files byte-identical. Do not run the database test SQL against shared data. [V019](../database/README.md) seeds the 27 governorates. Select any active governorate for registration. The disposable demo includes Cairo fixtures and the supplied Aswan directory seed.

Copy backend/.env.example to backend/.env. For onboarding-only operation the original minimum account permissions were SELECT on governorates and neighborhoods, SELECT, INSERT and UPDATE on users and the three auth tables, SELECT and INSERT on idempotency_requests, and SELECT, INSERT, UPDATE and DELETE on user_addresses. Those grants alone do not support the full API. For the integrated educational demo prefer node demo.js, which provisions a disposable database; a persistent deployment needs a separately reviewed least-privilege grant plan for all mounted modules. Do not reuse a migration/root account in the deployed application. Set DB_NAME, DB_USER, DB_PASSWORD and DB_PORT. Set DB_PUBLIC_KEY to the trusted absolute path of this local MySQL instance's public_key.pem using forward slashes. Keep the private key on the database server. Generate OTP_KEY locally with `node -p "require('node:crypto').randomBytes(32).toString('hex')"` and keep it private. Changing it invalidates pending codes. Run `npm.cmd start` inside backend. The first output line is the port.

From the repository root, open a second terminal and run the full app with the API enabled.

```powershell
cd mobile
flutter pub get
flutter run -d chrome --web-hostname=localhost --web-port=7357 --dart-define=GHORBA_API=http://127.0.0.1:3000
```

WEB_ORIGIN must match the exact browser origin. Android emulator uses 10.0.2.2 for host loopback and may need a debug network policy. Omitting GHORBA_API keeps the existing mock workflow, which provides no authentication. Never use mock mode for protected data.

## HTTP contract

Send application/json to http://127.0.0.1:3000. For example in PowerShell

```powershell
$base = 'http://127.0.0.1:3000/auth'
$data = @{ phone='01000000001'; name='Demo'; governorate='القاهرة' }
$opts = @{ Method='Post'; ContentType='application/json; charset=utf-8' }
$r = Invoke-RestMethod "$base/request" @opts -Body ($data | ConvertTo-Json)
$data.challenge = $r.challenge
$data.code = Read-Host 'Six-digit local code'
$s = Invoke-RestMethod "$base/verify" @opts -Body ($data | ConvertTo-Json)
$headers = @{ Authorization="Bearer $($s.accessToken)" }
Invoke-RestMethod "$base/me" -Headers $headers
$s = Invoke-RestMethod "$base/refresh" @opts -Body (@{refreshToken=$s.refreshToken} | ConvertTo-Json)
Invoke-RestMethod "$base/logout" @opts -Headers @{ Authorization="Bearer $($s.accessToken)" }
```

For local demo login send phone on request, then challenge and code on verify. In Gmail mode supply the same normalized email at request and verify. For registration repeat the exact name and governorate at verification. An existing account retains its saved profile. Request returns 202 with an opaque challenge even for unavailable accounts. Resending replaces the previous challenge. Codes expire after five minutes or five failures. Issuance is limited to once per 30 seconds and five per hour per phone, plus process-local IP limits. Errors have shape `{"error":{"code":"invalid_code"}}`. Handle 400 input, 401 verification/session, 403 authorization, 409 retry and 429 throttling.

## Reuse

Import createPool, createApp, authenticate and allowRoles from auth.js. Pass a synchronous registerRoutes callback as the optional fifth argument. It runs after the auth routes and before the shared 404 and error handlers. Routes inherit the origin check and no-store policy. Body parsing and rate limits under /auth apply only to that prefix. Set appropriate limits and parsers for your own routes.

```js
function registerRoutes(app, db) {
  app.get('/protected', authenticate(db), allowRoles('provider', 'admin'),
    (req, res) => res.json({ role: req.user.role }))
}
const app = createApp(pool, key, deliver, origin, registerRoutes)
```

Read req.user.user_id and req.user.role from the DB-backed middleware. Check resource ownership separately. Bind query values with pool.execute and placeholders. Keep server secrets out of Dart.

Access tokens last up to 15 minutes. Refresh rotates both tokens within the original 30-day session. Serialize refresh requests and replace both tokens together. Logout requires a valid access token and revokes its session. Android stores only the refresh token using flutter_secure_storage 11.2.0. Access credentials remain in memory. Web and other platforms use memory only and require a fresh sign-in on restart. Account state is discarded at logout. Server revocation cannot be guaranteed while offline. A lost rotation response can require a new sign-in. Live mode uses API-backed screens for the tabs, account, directory, community and booking/payment flows. Run without GHORBA_API to access the separate offline prototype workflow.

## New development-only authentication modes

- Default demo mode is local, even if Gmail environment variables exist. Explicitly set OTP_MODE=gmail only when authorized to send real test emails and configure GMAIL_USER and GMAIL_APP_PASSWORD privately. Use synthetic accounts and a controlled test mailbox. Never commit app passwords.
- Gmail mode verifies control of the email address, NOT the asserted phone number. The existing educational schema uses is_phone_verified to enable active accounts; it is not proof of an SMS challenge. Production phone/email verification and migration policy need a separate design.
- An existing phone-only account cannot be claimed via a newly supplied email. Gmail OTP sign-in requires the exact previously bound email, rechecked on verification. Enrollment or recovery requires a separately authenticated owner; do not use public OTP as email enrollment. Switching between local and email OTP modes invalidates prior challenge signatures.
- POST /auth/password accepts a bearer session and {password} (8-128 characters) for first setup. An exact retry succeeds without replacing the hash. A different password after setup returns 409 password_already_set; this is not a reset endpoint. POST /auth/login accepts either phone or email plus password and returns the same session response as OTP verification. Scrypt hashes stay server-side.
- No live Gmail send, external place-data freshness, or standalone MongoDB tracking integration is certified by the automated suite.
