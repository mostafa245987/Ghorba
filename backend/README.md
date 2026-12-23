# Ghorba onboarding

**Development only. OTPs appear in the local server terminal. No SMS is sent.**

Use synthetic data and a disposable local MySQL database. The server binds to loopback and prints each short-lived test code to its private terminal. Never forward that terminal or retain its output. This adapter rejects non-development mode.

## Verify a fresh branch

Use Windows with Node 24+ (tested on 26), npm, Flutter with Dart 3.10+, and MySQL Server 8.0 including mysql.exe and mysqld.exe. From the Git root in PowerShell run

```powershell
cd backend
npm.cmd ci --ignore-scripts
# Set MYSQL_BIN to your MySQL bin directory if installed elsewhere.
npm.cmd test
cd ..
node backend/preview.js ../ghorba-preview
cd ../ghorba-preview
flutter pub get
flutter test --dart-define=GHORBA_API=http://127.0.0.1:3000
```

The Node tests create a temporary server, random credentials and schema, apply all 17 migrations and clean up. They include an HTTP test of server.js. The Flutter test uses a simulated HTTP client. The preview command requires a new directory. Upstream stores Flutter lib contents at the Git root and omits teammate screens. The preview creates a clearly marked dashboard placeholder only in that directory.

## Local API setup

Use a fresh empty development schema such as ghorba_dev. With Git Bash and mysql on PATH, run from the repository root with an authorized local migration account

```bash
set -o pipefail
bash database/emit.sh apply | mysql --default-character-set=utf8mb4 -h127.0.0.1 -u "$MIGRATION_USER" -p ghorba_dev
```

The emitter supplies the file checksums. Keep database files byte-identical. Do not run the database test SQL against shared data. V002 needs a location catalog. For a disposable demo database only, insert a synthetic location with dummy geometry

```sql
INSERT INTO governorates(name_ar,center)
VALUES ('القاهرة',ST_GeomFromText('POINT(0 0)',4326));
```

Select Cairo in the app for this fixture. Other choices require matching active Arabic names. Mansoura maps to Dakahlia. Only governorate is persisted.

Copy backend/.env.example to backend/.env. Use a unique local account with SELECT on governorates, SELECT and INSERT on users, and SELECT, INSERT and UPDATE on otp_verifications, auth_sessions and session_refresh_tokens. Set DB_NAME, DB_USER, DB_PASSWORD and DB_PORT. Set DB_PUBLIC_KEY to the trusted absolute path of this local MySQL instance's public_key.pem using forward slashes. Keep the private key on the database server. Generate OTP_KEY locally with `node -p "require('node:crypto').randomBytes(32).toString('hex')"` and keep it private. Changing it invalidates pending codes. Run `npm.cmd start` inside backend. The first output line is the port.

For the full app copy only src/app/{app_layout,auth_api,onboarding_screen,otp_verification_screen}.dart into lib/src/app after comparing local edits. Keep the team's tabs. Run `flutter pub add http` and copy backend/flutter/test/onboarding_api_test.dart to test/. From the Flutter project root run

```powershell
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

For login send only phone on request, then challenge and code on verify. For registration repeat the exact name and governorate at verification. An existing account retains its saved profile. Request returns 202 with an opaque challenge even for unavailable accounts. Resending replaces the previous challenge. Codes expire after five minutes or five failures. Issuance is limited to once per 30 seconds and five per hour per phone, plus process-local IP limits. Errors have shape `{"error":{"code":"invalid_code"}}`. Handle 400 input, 401 verification/session, 403 authorization, 409 retry and 429 throttling.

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

Access tokens last up to 15 minutes. Refresh rotates both tokens within the original 30-day session. Serialize refresh requests and replace both tokens together. Logout requires a valid access token and revokes its session. Flutter holds the verified result only in AuthApi.session in memory. Persistent secure storage, automatic renewal, logout UI, live delivery, production TLS and distributed limits remain outside this onboarding slice.
