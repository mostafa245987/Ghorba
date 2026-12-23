# Flutter Integration Guide for Moghtareb Tracking Screen

Because only the standalone `tracking_screen.dart` file was present (without `pubspec.yaml` or the rest of the Flutter repository), your original `c:\Users\Office\Downloads\tracking_screen.dart` was **not** overwritten. This folder contains complete drop-in files that preserve your exact UI, RTL layout, colors, spacing, and widgets while wiring everything to the live Node.js + MongoDB + Socket.IO backend.

## 1. Exact Files to Add / Modify in Your Original Flutter Project

### Add these 4 new files into your `lib/` folder:
1. `lib/services/api_config.dart` (platform-safe base URL config — no `dart:io`, works on Android, iOS, Desktop, and Web)
2. `lib/models/tracking_models.dart` (typed JSON models for orders, technician, tracking, steps, chat, invoice, payment methods, support tickets)
3. `lib/services/moghtareb_api_service.dart` (`dio` client covering Auth, Orders, Technician, Security Code verification, Tracking, Chat, Invoice, and Support endpoints)
4. `lib/services/tracking_socket_service.dart` (`socket_io_client` manager with JWT auth, auto-reconnection, and clean disposal)

### Replace this 1 existing file:
5. `lib/screens/tracking_screen.dart` *(replace your existing `tracking_screen.dart` after verifying relative imports match your folder layout — e.g. `../components/*`, `../styles/global.dart`, `../utils/notifications.dart`, `invoice_rating_screen.dart`)*

### Modify these 2 existing files:
6. `pubspec.yaml` — add dependencies:
   ```yaml
   dependencies:
     dio: ^5.7.0
     socket_io_client: ^3.0.2
     url_launcher: ^6.3.1
   ```
   Then run:
   ```bash
   flutter pub get
   ```
7. **Whichever screen navigates to `TrackingScreen`** — pass the real `orderId` (MongoDB `_id` or `"9284"`) and JWT `authToken` from `login()`:
   ```dart
   final api = MoghtarebApiService();
   final token = await api.login(
     emailOrPhone: 'customer@moghtareb.app',
     password: 'Moghtareb@123',
   );

   Navigator.of(context).push(
     MaterialPageRoute(
       builder: (_) => TrackingScreen(
         orderId: '9284',
         authToken: token,
         apiService: api,
       ),
     ),
   );
   ```

## 2. Running on Emulator vs Physical Device

- **Android Emulator**: `ApiConfig` automatically uses `http://10.0.2.2:5000/api` and `http://10.0.2.2:5000`.
- **iOS Simulator / Web / Desktop**: `ApiConfig` automatically uses `http://localhost:5000/api` and `http://localhost:5000`.
- **Real Android Device** (same Wi-Fi network as your PC, port `5000` allowed in Windows Firewall):
  ```bash
  flutter run \
    --dart-define=API_BASE_URL=http://192.168.1.10:5000/api \
    --dart-define=SOCKET_URL=http://192.168.1.10:5000
  ```

## 3. Analyze & Verify in Your Flutter Repo

After copying the files into your real Flutter project, run:
```bash
flutter pub get
flutter analyze
flutter test
```

## 4. What Was Replaced vs Preserved

- **Preserved:** `AppTopBar`, `MapPreviewCard`, ETA pill, Technician Card + Security Code box + Safety note + `CopyButton`, Call & Chat buttons, `OrderStepper`, Cost & Protection Card, Local Support Supervisor Card, Cancel link, RTL layout, and all `AppColors`/`AppTextStyles`/`AppRadius`/`AppShadows`.
- **Replaced with Live Backend Data:**
  - Distance & ETA banner → `GET /api/orders/:id/tracking` + Socket.IO `tracking:updated`
  - Recenter button → refreshes live technician coordinates
  - Technician name, rating, reviews count, phone, and protected security code → `GET /api/orders/:id/technician`
  - Security code verification notification → Socket.IO `order:securityCodeVerified`
  - Call button → phone dialer (`tel:`) via `url_launcher` (honest error toast if dialer unavailable; no fake masked calling)
  - Chat sheet, unread counter, real-time read receipts, auto-scroll, latest message preview → `GET/POST /api/orders/:id/messages`, `PATCH /api/orders/:id/messages/read` + Socket.IO `chat:message` / `chat:readReceipt`
  - 4-stage timeline & order number `#9284` → `GET /api/orders/:id` + Socket.IO `order:statusUpdated`
  - Inspection fee (`50 EGP`), payable total, payment methods (`كاش`, `إنستاباي / محفظة`), warranty (`14 يوم`) → `GET/PATCH /api/orders/:id/invoice` + Socket.IO `order:invoiceUpdated`
  - Support supervisor button → existing ticket status list (`GET /api/orders/:id/support`) + ticket creation (`POST /api/orders/:id/support`)
  - Cancel link → confirmation dialog with optional reason wired to `PATCH /api/orders/:id/cancel` + Socket.IO `order:cancelled`
  - Added loading state, error retry state, pull-to-refresh, empty chat state, reconnection resync (`onReconnected`), `clearListeners()` + `dispose()` socket cleanup, and `ScrollController`/`TextEditingController` disposal.

## 5. Required `MapPreviewCard` Handoff (Flutter Team)

`../components/map_preview_card.dart` is not present on this machine, so `TrackingScreen` keeps calling only the known parameters (`height`, `showRouteAndCourier`, `locationBadgeText`, `onRecenterTap`) without inventing unverified arguments.

When integrating inside the full Flutter repository, the Flutter team should:
1. Inspect `lib/components/map_preview_card.dart` (and check whether it uses a custom painter, `google_maps_flutter`, `flutter_map`, or `mapbox_maps_flutter`).
2. Add optional live coordinate parameters backed by `_tracking` (which already updates automatically on every Socket.IO `tracking:updated` event):
   - `customerLat`: `tracking.customerLocation.lat`
   - `customerLng`: `tracking.customerLocation.lng`
   - `technicianLat`: `tracking.technicianLocation.lat`
   - `technicianLng`: `tracking.technicianLocation.lng`
3. Update the technician marker/pin position whenever `technicianLat`/`technicianLng` change, and keep `customerLat`/`customerLng` anchored at the customer's address.

## 6. Android Manifest Permissions & HTTP Dev Config

In `android/app/src/main/AndroidManifest.xml`, ensure:

```xml
<uses-permission android:name="android.permission.INTERNET" />

<!-- Required on Android 11+ so url_launcher canLaunchUrl('tel:...') returns true -->
<queries>
    <intent>
        <action android:name="android.intent.action.DIAL" />
        <data android:scheme="tel" />
    </intent>
</queries>

<!-- For local HTTP dev server ONLY (use HTTPS in production): -->
<application
    android:usesCleartextTraffic="true"
    ...>
```
