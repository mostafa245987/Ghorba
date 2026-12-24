# Ghorba

Ghorba is an Arabic, right-to-left Flutter prototype for newcomers exploring local services. It includes registration and phone verification, home, governorate and service details, explore, community, map, booking, tracking, invoice and rating, and account screens.

**The app starts in mock mode.** Live setup requires [V019 and its 27-governorate catalog](database/README.md). The disposable demo supplies neighborhood examples for Cairo only. API mode includes phone onboarding, sessions, account and address management, home, search, a local coordinate map, saved items, the starter guide, provider listings, admin decisions, housing, reciprocal roommate matching and monthly expenses. [Community Q&A, reports and moderation](backend/COMMUNITY.md) use the live API with [V018](database/V018.md). [Booking, tracking, invoices, simulated payments, warranties and reviews](backend/BOOKING.md) use the canonical Express/MySQL API with V009–V012. See [account setup](backend/README.md#slice-1-development-walkthrough), [directory API and role walkthrough](backend/DIRECTORY.md) and [resident workflows](backend/LIVING.md). OTPs appear only in the development terminal. No SMS is sent and payments are simulated.

## Start the prototype

Use Flutter stable with Dart 3.13.5 or a compatible later 3.x release. Chrome is the simplest local target.

```sh
git clone --branch team-integration/organized-project https://github.com/mostafa245987/Ghorba.git
cd Ghorba/mobile
flutter pub get
flutter run -d chrome
```

The entry point is [mobile/lib/main.dart](mobile/lib/main.dart). The default workflow needs no database or API credentials. To connect onboarding to the local API, follow the [setup guide](docs/setup.md).

## Repository map

| Directory | Contents |
| --- | --- |
| [mobile](mobile/) | Full Flutter project, six platform targets and widget tests |
| [backend](backend/README.md) | Express authentication API, middleware, configuration and isolated MySQL tests |
| [database](database/README.md) | 17 ordered migrations, SQL checks, evidence and the [editable ERD](database/Ghorba.drawio) |
| [docs](docs/architecture.md) | Architecture, [setup](docs/setup.md) and [contribution guide](docs/contributing.md) |

On Windows without developer-mode symlinks, use `./tool/prepare-android.ps1` from mobile instead of the first `flutter pub get` for Android. It retries the desktop link error and checks secure-storage registration. For web-only setup use `dart pub get` then `flutter run --no-pub -d chrome`. Do not use --no-pub to bypass an Android setup error.

## Verify changes

From the repository root, use the following commands. The final two require Node, npm and the local MySQL binaries described in the [backend guide](backend/README.md).

```sh
cd mobile
flutter pub get
flutter analyze
flutter test
flutter test --dart-define=GHORBA_API=http://127.0.0.1:3000 test/onboarding_api_test.dart
flutter build web
cd ../backend
npm ci --ignore-scripts
npm test
```

The default test run skips the three API-mode cases. The second Flutter test command runs those cases using a simulated HTTP client. The Node suite runs real HTTP requests against a disposable MySQL instance.

## Team workflow

Start your feature branch from the organized branch, keep changes within your feature, and open a pull request for review. The [contribution guide](docs/contributing.md) explains how to bring earlier screen work into the new layout without restoring duplicate paths.
