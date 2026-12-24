# Ghorba

Ghorba is an Arabic, right-to-left Flutter application for newcomers exploring local services, with a local Express/MySQL backend and a separate offline prototype. It includes registration and phone verification, home, governorate and service details, explore, community, map, booking, tracking, invoice and rating, and account screens.

**The app starts in mock mode.** Live setup requires [V020, including the V019 governorate catalog](database/README.md). The disposable demo supplies neighborhood examples for Cairo only. API mode includes phone onboarding, sessions, account and address management, home, search, a local coordinate map, saved items, the starter guide, provider listings, admin decisions, housing, reciprocal roommate matching and monthly expenses. [Community Q&A, reports and moderation](backend/COMMUNITY.md) use the live API with [V018](database/docs/V018.md). [Booking, tracking, invoices, simulated payments, warranties and reviews](backend/BOOKING.md) use the canonical Express/MySQL API with V009–V012. See [account setup](backend/README.md#slice-1-development-walkthrough), [directory API and role walkthrough](backend/DIRECTORY.md) and [resident workflows](backend/LIVING.md). OTPs appear only in the development terminal. No SMS is sent and payments are simulated.

## Run the connected app (Windows + Android emulator)

Use two terminals from this project root. In the first, keep the development API running:

```powershell
cd backend
npm.cmd ci --ignore-scripts
node demo.js
```

In the second terminal:

```powershell
cd mobile
./tool/prepare-android.ps1
flutter devices
flutter run -d <emulator-id> -t lib/main.dart --dart-define=GHORBA_API=http://10.0.2.2:31985
```

Use a fictional name and phone, select one of the 27 governorates, and request an OTP. Enter the newest six-digit code shown in the first terminal. Never share the terminal or OTP. No SMS is sent. This local demo requires the PC and API to stay running; its isolated data is disposable. The example neighborhoods and providers are Cairo-only, not nationwide coverage.

## Start the prototype

Use Flutter stable with Dart 3.13.5 or a compatible later 3.x release. Chrome is the simplest local target.

```sh
cd mobile
flutter pub get
flutter run -d chrome
```

Run these commands from the current full-backend checkout; the earlier organized-project branch is a historical snapshot. The entry point is [mobile/lib/main.dart](mobile/lib/main.dart). The default workflow needs no database or API credentials. To connect onboarding to the local API, follow the [setup guide](docs/setup.md).

## Repository map

| Directory | Contents |
| --- | --- |
| [mobile](mobile/) | Full Flutter project, six platform targets and widget tests |
| [backend](backend/README.md) | Express REST API (auth, account, directory, living, community, booking), middleware, configuration and isolated MySQL tests |
| [database](database/README.md) | 20 ordered migrations including private community bookmarks, SQL checks, evidence and the [editable ERD](database/erd/Ghorba.drawio) |
| [docs](docs/architecture.md) | Architecture, [setup](docs/setup.md) and [contribution guide](docs/contributing.md) |

On Windows without developer-mode symlinks, use `./tool/prepare-android.ps1` from mobile instead of the first `flutter pub get` for Android. It retries the desktop link error and checks secure-storage registration. For web-only setup use `dart pub get` then `flutter run --no-pub -d chrome`. Do not use --no-pub to bypass an Android setup error.

## Verify changes

From the repository root, use the following commands. The final two require Node, npm and the local MySQL binaries described in the [backend guide](backend/README.md).

```sh
cd mobile
flutter pub get
flutter analyze
flutter test
flutter test --dart-define=GHORBA_API=http://127.0.0.1:3000 test/onboarding_api_test.dart test/live_gui_api_test.dart
flutter build web
cd ../backend
npm ci --ignore-scripts
npm test
```

The default test run skips API-mode-only cases. The second Flutter test command exercises the onboarding and restored GUI API tests using simulated HTTP clients. The Node suite runs real HTTP requests against a disposable MySQL instance.

## Acceptance and limitations

See [requirements traceability](docs/requirements-traceability.md), [mounted endpoint inventory](docs/endpoints.md), and [final branded Android smoke evidence](docs/final-smoke/README.md). The local disposable demo uses synthetic records, no actual SMS, no real payments and no street-tile map. The 27 governorates are DB-backed reference data; neighborhood and directory examples are limited to the seeded area.

## Team workflow

Start your feature branch from the organized branch, keep changes within your feature, and open a pull request for review. The [contribution guide](docs/contributing.md) explains how to bring earlier screen work into the new layout without restoring duplicate paths.
