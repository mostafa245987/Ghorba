# Moghtareb Tracking Backend

Complete production-structured **Node.js + Express + MongoDB (Mongoose) + Socket.IO** backend built for the **Moghtareb** Flutter Tracking Screen (`tracking_screen.dart`).

## Features Implemented
- **Authentication & Security**: JWT auth, `bcrypt` password hashing, strict order-ownership authorization, NoSQL injection sanitization, `helmet`, CORS, rate limiting, `express-validator`, centralized error handling.
- **Technician Info & Protected Verification Code**: Profile, rating (`4.9`, `184` reviews), skills, phone, verification badge. The order-specific `securityCode` is excluded from default queries (`select: false`) and returned **only** to the authenticated customer who owns that order. Technicians verify it via `POST /api/orders/:id/verify-code` using constant-time comparison.
- **Live Technician Tracking**: Real-time technician GPS updates persisted to MongoDB (`GeoJSON 2dsphere`), Haversine distance + urban ETA calculation, and instant Socket.IO broadcasting (`tracking:updated`).
- **Order Status & 4-Stage Timeline**: Enforced transitions across `confirmed` → `on_the_way` → `inspection` → `completed` (plus `cancelled`), timeline history, and live Socket.IO notifications.
- **Real-Time Customer–Technician Chat**: Persistent MongoDB chat with sender/receiver IDs, timestamps, unread counts, read receipts, REST endpoints, and Socket.IO instant messaging.
- **Order Cancellation**: Validates allowed statuses (`confirmed`, `on_the_way`), persists reason/date/canceller, prevents unauthorized cancellations, notifies both participants.
- **Cost, Invoice & Warranty**: Inspection fee (`50 EGP`, automatically deducted on repair), payment methods (`cash`, `instapay_wallet`), repair cost estimation, itemized invoice, and `14 days` warranty metadata. *(No fake payment gateway charges are executed.)*
- **Customer Support Requests**: Create/list order-linked support tickets with neighborhood supervisor routing and status tracking.

---

## Project Structure

```text
backend/
  src/
    config/         # env loader & MongoDB connection
    controllers/    # auth, order, technician, tracking, message, support, invoice
    middleware/     # JWT auth, validation & sanitization, rate limiting, error handler
    models/         # User, Technician, Order, Message, SupportRequest
    routes/         # Express routers mounted under /api
    services/       # distance/ETA, order helpers, tracking, notification emitter
    sockets/        # Socket.IO JWT auth & order room event handlers
    utils/          # ApiError, asyncHandler, constants, response, securityCode, validators
    app.js          # Express app configuration
    server.js       # HTTP + Socket.IO server entry point
  seed/
    seed.js         # Sample data matching tracking_screen.dart (#9284, Maadi, 50 EGP, 14 days)
  postman/
    Moghtareb_Tracking_API.postman_collection.json
  tests/
    distance.test.js
  scripts/
    check-syntax.js
  .env.example
  package.json
  README.md
```

---

## Prerequisites
- **Node.js** `>= 18.x` (includes `npm`)
- **MongoDB** (either **Local MongoDB Community Server** or **MongoDB Atlas**)

---

## Setup & Installation

```bash
cd backend
npm install
```

Copy `.env.example` to `.env`:
```bash
# PowerShell (Windows)
Copy-Item .env.example .env

# macOS / Linux
cp .env.example .env
```

Generate a strong `JWT_SECRET` and paste it into `.env`:
```bash
node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"
```

---

## Running MongoDB

### Option A: Local MongoDB
1. Install MongoDB Community Server and start the service (`mongod` or Windows Service `MongoDB`).
2. Keep `MONGO_URI=mongodb://127.0.0.1:27017/moghtareb` in `.env`.

### Option B: MongoDB Atlas (Cloud)
1. Create a free cluster at https://www.mongodb.com/atlas.
2. Add your IP address under **Network Access** and create a database user under **Database Access**.
3. Copy your SRV connection string into `.env`:
   ```env
   MONGO_URI=mongodb+srv://<username>:<password>@<cluster>.mongodb.net/moghtareb?retryWrites=true&w=majority
   ```

---

## Seed Sample Data & Run

```bash
# Seed customer, technician, support supervisor, order #9284, and initial chat message
npm run seed

# Start in development mode (auto-reload via nodemon)
npm run dev

# Start in production mode
npm start
```

### Seeded Demo Accounts
> Change these passwords before deploying anywhere public.

| Role | Email | Password |
|------|-------|----------|
| Customer | `customer@moghtareb.app` | `Moghtareb@123` |
| Technician | `tech@moghtareb.app` | `Moghtareb@123` |
| Support | `support@moghtareb.app` | `Moghtareb@123` |

Seeded Order:
- **Order Number**: `9284` (all `/api/orders/:id/...` endpoints accept either the MongoDB `_id` **or** `9284`)
- **Technician Security Code**: `MGT-4829` (returned **only** to the authenticated customer)
- **Location**: Street 10, Maadi, Cairo (~450 m apart)
- **Inspection Fee**: `50 EGP` | **Warranty**: `14 days`

---

## REST API Reference

Base URL: `http://localhost:5000/api`  
All private endpoints require `Authorization: Bearer <JWT_TOKEN>`.

### Health & Auth
| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `GET` | `/health` | Public | Server & MongoDB connection health |
| `POST` | `/auth/register` | Public | Register a customer or technician |
| `POST` | `/auth/login` | Public | Login with email/phone + password |
| `GET` | `/auth/me` | Bearer | Current user profile |

### Technicians
| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `GET` | `/technicians` | Bearer | List technicians (no security codes) |
| `GET` | `/technicians/:techId` | Bearer | Technician public profile |

### Orders
| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `GET` | `/orders` | Bearer | List authenticated user's orders |
| `POST` | `/orders` | Customer/Admin | Create a new order |
| `GET` | `/orders/:id` | Participant | Full order summary (security code for customer only) |
| `GET` | `/orders/:id/timeline` | Participant | 4-stage timeline and history |
| `GET` | `/orders/:id/technician` | Participant | Assigned technician info (+ `securityCode` for customer only) |
| `POST` | `/orders/:id/verify-code` | Technician/Admin | Verify customer's doorstep security code |
| `PATCH` | `/orders/:id/status` | Technician/Admin | Advance order status (`confirmed` → `on_the_way` → `inspection` → `completed`) |
| `PATCH` | `/orders/:id/cancel` | Participant | Cancel order if status is `confirmed` or `on_the_way` |

### Live Tracking
| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `GET` | `/orders/:id/tracking` | Participant | Customer location, technician location, Haversine distance & ETA |
| `PATCH` | `/orders/:id/tracking/location` | Technician/Admin | Update technician GPS (`{ lat, lng }`) & broadcast via Socket.IO |

### Chat
| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `GET` | `/orders/:id/messages` | Participant | Paginated chat history + unread count |
| `POST` | `/orders/:id/messages` | Participant | Send message (`{ content }`), saved in MongoDB & broadcast |
| `PATCH` | `/orders/:id/messages/read` | Participant | Mark received messages as read |

### Invoice, Pricing & Warranty
| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `GET` | `/orders/:id/invoice` | Participant | Inspection fee (`50 EGP`), payment methods, repair cost, invoice & warranty (`14 days`) |
| `PATCH` | `/orders/:id/invoice` | Participant | Technician sets estimate/items; customer selects payment method or approves estimate |

### Support Requests
| Method | Endpoint | Auth | Description |
|--------|----------|------|-------------|
| `POST` | `/orders/:id/support` | Participant | Open support ticket linked to the order |
| `GET` | `/orders/:id/support` | Participant | List support requests for the order |
| `GET` | `/support/:requestId` | Owner/Support/Admin | Retrieve single support request status |
| `PATCH` | `/support/:requestId` | Support/Admin | Update ticket status & resolution note |

#### Example: `GET /api/orders/9284/tracking`
```json
{
  "success": true,
  "message": "تم تحديث موقع الفني المباشر / Tracking info retrieved",
  "data": {
    "orderId": "...",
    "orderNumber": "9284",
    "status": "on_the_way",
    "neighborhood": "المعادي",
    "customerAddressLabel": "ش 10",
    "customerLocation": { "lat": 29.9602, "lng": 31.2584 },
    "technicianLocation": { "lat": 29.963, "lng": 31.2618, "updatedAt": "..." },
    "distanceMeters": 452,
    "distanceFormattedAr": "452 متر",
    "etaMinutes": 3,
    "etaFormattedAr": "خلال 3 دقائق",
    "estimatedArrivalAt": "...",
    "bannerTextAr": "الفني على بعد 452 متر • المعادي"
  }
}
```

---

## Socket.IO Real-Time Events

Connect with JWT authentication:
```js
const socket = io('http://localhost:5000', {
  auth: { token: '<JWT_TOKEN>' },
  transports: ['websocket'],
});
```

| Direction | Event | Payload |
|-----------|-------|---------|
| Client → Server | `order:join` | `{ orderId: "9284" }` |
| Client → Server | `order:leave` | `{ orderId: "9284" }` |
| Client → Server | `tracking:update` | `{ orderId: "9284", lat: 29.9615, lng: 31.2601 }` *(technician/admin)* |
| Client → Server | `chat:send` | `{ orderId: "9284", content: "..." }` |
| Client → Server | `chat:read` | `{ orderId: "9284" }` |
| Server → Client | `tracking:updated` | Full tracking payload with distance & ETA |
| Server → Client | `order:statusUpdated` | Updated status, steps, timeline, invoice & warranty |
| Server → Client | `order:cancelled` | Cancellation info & updated timeline |
| Server → Client | `order:securityCodeVerified` | `{ verifiedAt }` |
| Server → Client | `order:invoiceUpdated` | Updated pricing & invoice |
| Server → Client | `chat:message` | Persisted message object |
| Server → Client | `chat:readReceipt` | `{ orderId, readBy, readAt }` |
| Server → Client | `notification` | Notification event (`titleAr`, `bodyAr`, `type`) |

---

## Testing
1. Import `postman/Moghtareb_Tracking_API.postman_collection.json` into Postman.
2. Verify collection variables (`baseUrl`, `customerToken`, `technicianToken`, `orderId`).
3. Run **POST Login Customer (Seeded)** — automatically sets `customerToken`.
4. Run **POST Login Technician (Seeded)** — automatically sets `technicianToken` and `technicianId`.
5. Run **POST Login Support (Seeded)** — automatically sets `supportToken` (needed for `PATCH /support/:requestId`).
6. Test all Auth, Technician, Order, Tracking, Status, Chat, Invoice, Support, and Cancellation requests.
7. Run local unit checks (no MongoDB required):
   ```bash
   npm run test:distance
   npm run lint:syntax
   ```
8. Run full end-to-end REST + Socket.IO verification (requires MongoDB running, `npm run seed`, and backend server started):
   ```bash
   npm run test:e2e
   ```

---

## Connecting Your Flutter App

See [`../flutter_integration/INTEGRATION_GUIDE.md`](../flutter_integration/INTEGRATION_GUIDE.md) for the exact files to copy/modify.

### Running on an Android Emulator
- Backend runs on `http://localhost:5000` on your PC.
- Android Emulator reaches your PC at `http://10.0.2.2:5000`.
- `ApiConfig` already selects `http://10.0.2.2:5000/api` and `http://10.0.2.2:5000` automatically on Android.
- Run:
  ```bash
  flutter run
  ```

### Running on a Real Android Device
1. Connect your phone and PC to the same Wi-Fi network.
2. Find your PC's IPv4 address (`ipconfig` on Windows, e.g. `192.168.1.10`).
3. Allow TCP port `5000` through Windows Firewall.
4. Run Flutter with `--dart-define`:
   ```bash
   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5000/api --dart-define=SOCKET_URL=http://192.168.1.10:5000
   ```
   *(Replace `192.168.1.10` with your PC's actual IPv4 address.)*

---

## Troubleshooting Common Errors

| Error / Symptom | Likely Cause | Fix |
|-----------------|--------------|-----|
| `Missing required environment variable(s): MONGO_URI, JWT_SECRET` | `.env` file missing or incomplete | Copy `.env.example` to `.env` and fill both values |
| `MongoServerSelectionError: connect ECONNREFUSED 127.0.0.1:27017` | Local MongoDB service isn't running | Start the `MongoDB` Windows Service or use a MongoDB Atlas SRV URI |
| `401 AUTH_REQUIRED` / `TOKEN_INVALID` | Missing or expired JWT header | Re-run `POST /auth/login` and pass `Authorization: Bearer <token>` |
| `403 ORDER_ACCESS_DENIED` | Logged-in user is not the order's customer, assigned technician, support, or admin | Log in as the correct participant for that order |
| `409 CANCELLATION_NOT_ALLOWED` | Trying to cancel after `inspection` or `completed` | Cancellation is only allowed during `confirmed` or `on_the_way` |
| `409 TRACKING_INACTIVE` | Updating technician location on a `completed` or `cancelled` order | Location updates are only allowed for active orders |
| `bcrypt` install fails on Windows | Older Node version without prebuilt binary | Install Node.js 18 or 20 LTS (`winget install OpenJS.NodeJS.LTS`) |
| Android real device cannot connect | Using `localhost` / `10.0.2.2` or blocked by firewall | Pass your PC's Wi-Fi IP via `--dart-define` and allow port `5000` |
| `flutter analyze` errors on missing imports | Drop-in files copied without adjusting relative paths | Confirm all 5 files match your project's `lib/` layout |

---

## What Requires External Services
- **Online Payment Processing (InstaPay / Mobile Wallet / Card)**: The backend stores payment method selection and invoice totals only; live payment capture requires integrating a provider such as Paymob, Fawry, or Kashier.
- **Push Notifications (FCM / APNs) & SMS/WhatsApp**: Real-time in-app notifications work via Socket.IO. Background push notifications when the app is closed require configuring Firebase Cloud Messaging or an SMS provider inside `src/services/notification.service.js`.
- **Live Map Tiles & Turn-by-Turn Routing**: Distance/ETA is calculated via Haversine + urban road factor. Turn-by-turn street routing requires Google Directions API / Mapbox / OSRM.
- **Direct Phone Masking**: Tapping Call uses the technician's phone number with `tel:` launcher; masked VoIP calling requires a provider like Twilio or Agora.
