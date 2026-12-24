# Local setup

## Run the UI

From the repository root, enter `mobile`, run `flutter doctor`, then `flutter pub get` and `flutter run -d chrome`. Use `flutter devices` to choose another configured platform. The project was assembled with Flutter 3.47.7. Android requires an Android toolchain. Apple builds require macOS and Xcode.

Mock mode uses sample details and lets you explore the existing screens without a verified account. Never use mock mode to authorize access to private data.

For a disposable Android test use the [Slice 1 guide](../backend/README.md#slice-1-development-walkthrough). On Windows without symlink support, run `./tool/prepare-android.ps1` in mobile. It handles the desktop plugin-link failure without changing Windows settings. After a previous incomplete Android build, rebuild and reinstall the debug APK after checking registration. The app blocks restoration if its secure-storage plugin is unavailable.

## Run the live local Android demo

The recommended full-system walkthrough uses a disposable MySQL installation. From the repository root, open a private terminal and run:

```powershell
cd backend
npm.cmd ci --ignore-scripts
node demo.js
```

Keep this terminal running. It applies V001-V019 and starts the API at `http://127.0.0.1:31985`. Create an Android emulator in Android Studio; in another terminal, from the repository root:

```powershell
cd mobile
./tool/prepare-android.ps1
flutter devices
flutter run -d <emulator-id> -t lib/main.dart --dart-define=GHORBA_API=http://10.0.2.2:31985
```

Use a fictional phone/name for registration. The six-digit OTP appears only in the private server terminal; no SMS is sent. Keep the backend running during app restarts. Closing the demo destroys its disposable data. The APK is local-emulator-only, not a hosted release. All 27 governorates are available in live mode; synthetic neighborhoods and services are seeded in Cairo only.

## Run a separately configured local API

1. Follow the [backend guide](../backend/README.md) for the Windows toolchain, a disposable local schema, an active Cairo fixture and a private backend/.env file. The [database guide](../database/README.md) documents the schema and checks.
2. Start the backend on loopback with `npm start` from backend. Keep its terminal private. Codes appear in that terminal only. No SMS is sent.
3. From mobile run `flutter run -d chrome --web-hostname=localhost --web-port=7357 --dart-define=GHORBA_API=http://127.0.0.1:3000`. Use the exact origin in WEB_ORIGIN.
4. Use synthetic test data and select Cairo for the demo fixture. Enter the six digits printed by the backend. Use the same test number for subsequent login.

Stop the processes with Ctrl+C. Restart Flutter without the define to return to mock mode. The API URL is public configuration. Database credentials and the OTP key belong only on the server.
