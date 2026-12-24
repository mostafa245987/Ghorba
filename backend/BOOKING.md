# Booking, tracking, invoices and reviews

This flow uses the canonical Express server (`backend/server.js`) with MySQL 8 and migrations V009–V012. Payments are simulated bookkeeping rows only. **No real money moves and no SMS is sent.** Use the disposable demo (`node demo.js`) with synthetic accounts and data only.

The demo seeds provider `+201000000026` («فني حجوزات تجريبي») with an approved profile, service «إصلاح تجريبي», two future slots and addresses for residents `01000000023` and `01000000025`. Admin is `01000000022`. OTPs appear only in the server terminal/log.

## HTTP

All paths below use `/api/v1/booking`, an active phone-verified Bearer session and JSON up to 32 KiB. IDs are strings. Every mutating booking request locks the actor row first. Booking status updates and invoice edits rely on the V010–V012 triggers for immutable terms, permitted transitions, the consumed arrival PIN and exact line arithmetic. Errors use `{"error":{"code":"..."}}`: 400 input, 403 role/ownership, 404 invisible or nonparticipant resource, 409 state conflict/retryable transition, 429 throttling.

* `GET /providers/:id/slots` returns public open future slots with `capacity`, `reserved` and `available`. `GET /providers/:id/reviews` returns public reviews without user or booking IDs. `GET /providers/:id/slots` and reviews only expose approved active providers.
* Provider slot management: `GET /slots/mine` (paged), `POST /slots` with `{"startsAt":"2030-01-01T10:00:00Z","endsAt":"2030-01-01T12:00:00Z","capacity":2}` and `PUT /slots/:id` with `{"status":"open"}` or `closed`. Windows must be future UTC, non-overlapping and capacity 1–50. Existing slots with live reservations cannot be removed; close them instead.
* Customer booking: `POST /bookings` with `Idempotency-Key` and `providerId`, `serviceId`, `addressId`, `issueTags` (array up to 8 strings), `problemDescription` (required), `urgency` (`scheduled` or `emergency`), `slotId` (required for scheduled, null for emergency), `paymentMethod` (`cash` or `instapay`) and optional `note`. The validated payload digest is bound to the actor and key. Replaying the same intent returns the original booking; reusing the key for different input returns 409. The customer row lock and slot row lock plus `slot_reservations` live-seat uniqueness enforce capacity, including concurrent requests. Scheduled seats expire after 15 minutes or at slot start; expired holds reject confirmation with `hold_expired`. `GET /bookings` lists own bookings; provider uses `?role=provider`. `GET /bookings/:id` is visible only to the customer and assigned technician.
* Status: `PUT /bookings/:id/status` with `{"status":"...","note":"..."}`. Technician: `pending→confirmed→en_route→inspecting→in_progress→completed`. Customer or technician can cancel in `pending`, `confirmed` or `en_route`; terminal states cannot change. `inspecting` requires a consumed, unexpired `booking_pins` row. Arrival PIN: customer `POST /bookings/:id/arrival-pin` while `en_route` returns a six-digit one-time code that expires in 10 minutes; only its hash is stored. Technician `POST /bookings/:id/pin` with `{"pin":"123456"}` checks it with constant-time comparison, locks after five wrong attempts, consumes it once and moves the booking to `inspecting`. Requesting a new PIN invalidates the previous open PIN.
* Tracking: provider `PUT /bookings/:id/tracking` with `{"lat":30.05,"lon":31.05,"etaMinutes":12}` while `en_route`; both participants read `GET /bookings/:id/tracking`. Location rows are cleared when inspection starts. Updates are coordinate pairs and ETA, not street maps.
* Messages: participants only. `GET /bookings/:id/messages`, `POST /bookings/:id/messages` with `{"body":"..."}`, `PUT /bookings/:id/messages/read` marks the other participant's messages read. Completed and cancelled bookings reject new messages. Lists never expose account IDs or phone numbers.
* Invoice: completion creates one draft invoice with the immutable inspection line from the booking snapshot. `GET /bookings/:id/invoice` is participant-only. Provider `PUT /bookings/:id/invoice/lines` replaces non-inspection lines (`labor`, `parts`, `platform_fee`) while draft only; quantity and unit price are decimal strings. Provider `POST /bookings/:id/invoice/issue` validates the inspection line and writes exact `DECIMAL` header totals by trigger. Issued invoices and lines are immutable. Draft headers contain zero amounts until issued.
* Simulated payment: customer `POST /invoices/:id/pay` with `Idempotency-Key` and optional `{"simulate":"declined"}`. Default succeeds. Cash/InstaPay is the stored method; a zero total settles with operation `zero_settlement` and method `none`. The actor lock, request digest and V012 triggers prevent duplicate effective payments and conflicting retries. A declined payment leaves the invoice unpaid so another key can retry; replaying the same key returns the original declined result. Successful settlement creates an active 14-day warranty.
* Warranty: customer `POST /invoices/:id/warranty/claim` once while the warranty is active and not expired. Refunded invoices void their warranty.
* Review: customer `POST /bookings/:id/review` with `rating` 1–5, optional `comment` up to 1000 and `tags` up to 8 after a completed booking. One review per booking. Provider rating counters update by trigger; public reviews omit private identities. Reviews can be reported through `/api/v1/community/reports` with `kind:"review"` and the exact review ID (V018).
* Disputes and refunds: customer `POST /invoices/:id/disputes` with `reason` on a settled invoice (one dispute per invoice). Admin `GET /admin/disputes?status=open|resolved|dismissed`, `PUT /admin/disputes/:id` with `{"status":"resolved"|"dismissed","resolution":"..."}`. While a dispute is open the invoice is `disputed` and refund is blocked. After resolution it is `paid` again. Admin `GET /admin/invoices?status=...` and `POST /invoices/:id/refund` with `Idempotency-Key` refund the full settled amount through a new simulated transaction, reversing the provider earnings ledger and voiding the warranty. Admin routes require the active admin role.

No route exposes `user_id`, technician account IDs, phone numbers, password/session data, request hashes or idempotency internals.

## Flutter (API mode)

Run with `--dart-define=GHORBA_API=http://10.0.2.2:31985`. The existing prototype screens keep working without the define. With the define:

* Account tab → «حجوزاتي وطلبات الصيانة» (customer), «أعمالي ومواعيدي» (provider) or «الفواتير والنزاعات» (admin) opens `BookingPage`/`BookingDetailPage`.
* Provider detail (Explore/home/map) shows «طلب معاينة / حجز موعد» for residents. `BookingRequestScreen` branches to `BookingRequestPage` when API mode is enabled, loads provider services, addresses, slots and fee, retries failed loads, and reuses an idempotency key per validated payload.
* `TrackingScreen` and `InvoiceRatingScreen` branch to the API booking/detail screens when API mode is enabled; their mock versions are unchanged without the define.
* Customer screen actions: tracking and map coordinates, arrival PIN request, invoice payment simulation (success/decline), warranty claim, dispute reason, one-time review. Provider screen actions: accept, start route, update coordinates/ETA, verify PIN (error shows remaining attempts), start repair, complete, edit draft lines and issue. Admin screen actions: inspect open disputes, record resolution, review invoices and refund paid ones. All mutating controls disable while a request is in flight and errors keep the screen usable for retry. Loads use a ticket guard so stale replies cannot overwrite newer state.

## Verification

Backend (`cd backend && npm.cmd test`): 53 tests pass on isolated disposable MySQL 8. The booking suite covers slot ownership/validation/overlap, idempotency and privacy, concurrent capacity (`slot_full`), expired hold rejection, cancellation release, status transitions, wrong/one-time PIN, tracking and messages, draft line edit + issue exact decimal totals (`50 + 1.5×20.01→30.02 + 10.50 + 3.00 = 93.52`), payment idempotency and decline retry, zero settlement, warranty claim, completed-only one-time review, public review projection, review report target, disputes, refund concurrency and exact zero earnings ledger sum.

Flutter (`cd mobile`): `flutter analyze` reports no issues; `flutter test` passes 31 tests (3 API-mode tests skipped by default, including new compact 320×568 RTL 1.6x booking/payment tests); `flutter test --dart-define=GHORBA_API=http://10.0.2.2:31985 test/onboarding_api_test.dart` passes 3/3.

### Local Android evidence

External evidence folder `ghorba-phase5` beside the checkout holds disposable synthetic screenshots (`01-login-customer.png` … `39-customer-refunded-warranty-voided.png`). Observed flow on `emulator-5554` with debug APK against `node demo.js`:

| Captures | Observed flow |
|---|---|
| 01-login-customer, 02-provider-booking-entry, 03–05-booking-form* | Resident 01000000023 signs in, opens provider 26 details and fills a scheduled request |
| 06-booking-created-detail, 08-provider-bookings | Booking GH-6A5F7925FE created as pending; provider 26 sees it in أعمالي |
| 09-provider-slots, 10-provider-booking-detail, 11–12-provider-tracking-updated | Provider sees seeded slots, accepts, starts route and saves tracking 30.05/31.05/12 min |
| 13-customer-tracking, 14-customer-arrival-pin | Customer sees tracking and requests one-time PIN [redacted] (shown once, expires 10 min) |
| 15-provider-wrong-pin-error, 16-provider-inspecting-after-pin | Provider enters wrong PIN → remaining 4; correct PIN moves booking to جاري المعاينة |
| 17-provider-completed-invoice-draft, 18–19-provider-invoice-lines*, 20–21-provider-invoice-issued | Provider completes, adds labor 30.50 and parts 15.00, keeps inspection 50.00 and issues a 95.50 invoice |
| 22-customer-invoice-unpaid, 23-customer-payment-declined, 24-customer-invoice-paid, 25-customer-warranty-claimed | Customer simulates decline then success; invoice paid and warranty active; claim recorded |
| 26–27-customer-review-*, 28-customer-dispute-dialog, 29-customer-dispute-open | Customer rates 5 with comment and opens a dispute; invoice shows قيد النزاع |
| 31–34-admin-disputes*, 35–37-admin-invoices*, 36-admin-refund-confirm | Admin 22 sees the open dispute, resolves it for the customer and refunds 95.50 (status مستردة) |
| 38-after-restart-admin-refunded, 39-customer-refunded-warranty-voided | Force-stop/relaunch restores the admin session and refunded invoice; customer sees the refunded invoice and voided warranty |

A Flutter controller-lifecycle assertion found during the dispute dialog was fixed (prompt controller owned by a stateful dialog) and the APK rebuilt before the admin step. The booking, payment, dispute, refund and restart observations above are from that rebuilt APK. Messaging and provider-only slot/creation edge cases are covered by backend and Flutter tests; the manual emulator pass above focused on booking lifecycle, payment, dispute/refund and restart persistence.

## Phase 6A safeguards

- Public slots must start in the future. Both slot lists exclude expired holds from reserved seats. Creating a booking still locks the slot and retires expired pending bookings before assigning a seat.
- New arrival challenges use domain-separated HMAC-SHA256 with the server OTP key and key version 2. Keep the key stable across restarts. Outstanding version 1 challenges can finish only within their original lifetime and attempt limit. Unknown versions require the resident to request a new code. Reissuing closes the previous challenge. Never record a code in evidence.
- Quantities allow six whole digits and two fractional digits. EGP prices and totals allow eight whole digits and two fractional digits. The server rounds each product to the nearest piastre, ties up, and checks the sum including inspection before draft replacement. Invalid values return HTTP 400.
- New review comments and tags containing recognizable phone numbers or email addresses are rejected. The public list also suppresses matching older content. Pattern checks cannot identify every disguised contact or personal detail.
