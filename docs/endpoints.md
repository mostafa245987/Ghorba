# Mounted API endpoint inventory

80 explicit method/path declarations in the canonical Express server after the-newst integration. Excludes the static /media/aswan mount and the separate, unmounted tracking-backend prototype. Auth routes use `/auth`; other modules use `/api/v1`. Parameterized paths count as one declaration, and distinct methods count separately. This is a source inventory, not an assertion that all routes were exercised by a single test run. Excludes old unmounted route drafts.

Role and resource rules: OTP request/verify, password login and governorate lookup do not require an existing access token; refresh requires a valid refresh credential. Password setup requires a valid access session; an exact first-setup retry is accepted, but overwriting a password returns 409 password_already_set. Protected writes require sessions and applicable roles, ownership or administrative authority. Living requires `user`; provider management and slots require `provider`; moderation/refunds require `admin`. See the module guides for detailed payload and state rules.

## Auth (7)

Source: `backend/auth.js`

| Method | Mounted path |
|---|---|
| POST | `/auth/request` |
| POST | `/auth/verify` |
| POST | `/auth/password` |
| POST | `/auth/login` |
| POST | `/auth/refresh` |
| GET | `/auth/me` |
| POST | `/auth/logout` |

## Account (9)

Source: `backend/account.js`

| Method | Mounted path |
|---|---|
| GET | `/api/v1/governorates` |
| GET | `/api/v1/governorates/:id/neighborhoods` |
| GET | `/api/v1/me` |
| GET | `/api/v1/me/addresses` |
| PATCH | `/api/v1/me` |
| POST | `/api/v1/me/addresses` |
| PATCH | `/api/v1/me/addresses/:id` |
| PUT | `/api/v1/me/addresses/:id/default` |
| DELETE | `/api/v1/me/addresses/:id` |

## Directory (11)

Source: `backend/directory.js`

| Method | Mounted path |
|---|---|
| GET | `/api/v1/directory/centers` |
| GET | `/api/v1/directory/categories` |
| GET | `/api/v1/directory/` |
| GET | `/api/v1/directory/items/:kind/:id` |
| PUT | `/api/v1/directory/saved/:kind/:id` |
| GET | `/api/v1/directory/guide` |
| PUT | `/api/v1/directory/guide/:id` |
| GET | `/api/v1/directory/mine` |
| PUT | `/api/v1/directory/mine` |
| GET | `/api/v1/directory/moderation` |
| PUT | `/api/v1/directory/moderation/:id` |

## Living (15)

Source: `backend/living.js`

| Method | Mounted path |
|---|---|
| GET | `/api/v1/living/options` |
| GET | `/api/v1/living/housing` |
| GET | `/api/v1/living/housing/mine` |
| GET | `/api/v1/living/housing/:id` |
| POST | `/api/v1/living/housing` |
| PUT | `/api/v1/living/housing/:id` |
| PUT | `/api/v1/living/housing/:id/status` |
| PUT | `/api/v1/living/housing/:id/saved` |
| GET | `/api/v1/living/roommates/me` |
| PUT | `/api/v1/living/roommates/me` |
| GET | `/api/v1/living/roommates` |
| GET | `/api/v1/living/expenses` |
| POST | `/api/v1/living/expenses` |
| PUT | `/api/v1/living/expenses/:id` |
| DELETE | `/api/v1/living/expenses/:id` |

## Community (11)

Source: `backend/community.js`

| Method | Mounted path |
|---|---|
| GET | `/api/v1/community/posts` |
| GET | `/api/v1/community/posts/:id` |
| POST | `/api/v1/community/posts` |
| POST | `/api/v1/community/posts/:id/answers` |
| PATCH | `/api/v1/community/items/:kind/:id` |
| PUT | `/api/v1/community/items/:kind/:id/vote` |
| POST | `/api/v1/community/reports` |
| GET | `/api/v1/community/reports` |
| GET | `/api/v1/community/queue` |
| PUT | `/api/v1/community/queue/:id` |
| PUT | `/api/v1/community/moderate/:kind/:id` |

## Booking (27)

Source: `backend/booking.js`

| Method | Mounted path |
|---|---|
| GET | `/api/v1/booking/bookings` |
| POST | `/api/v1/booking/bookings` |
| GET | `/api/v1/booking/bookings/:id` |
| PUT | `/api/v1/booking/bookings/:id/status` |
| POST | `/api/v1/booking/bookings/:id/arrival-pin` |
| POST | `/api/v1/booking/bookings/:id/pin` |
| GET | `/api/v1/booking/bookings/:id/messages` |
| POST | `/api/v1/booking/bookings/:id/messages` |
| PUT | `/api/v1/booking/bookings/:id/messages/read` |
| GET | `/api/v1/booking/bookings/:id/tracking` |
| PUT | `/api/v1/booking/bookings/:id/tracking` |
| GET | `/api/v1/booking/bookings/:id/invoice` |
| PUT | `/api/v1/booking/bookings/:id/invoice/lines` |
| POST | `/api/v1/booking/bookings/:id/invoice/issue` |
| POST | `/api/v1/booking/bookings/:id/review` |
| POST | `/api/v1/booking/invoices/:id/pay` |
| POST | `/api/v1/booking/invoices/:id/refund` |
| POST | `/api/v1/booking/invoices/:id/disputes` |
| POST | `/api/v1/booking/invoices/:id/warranty/claim` |
| GET | `/api/v1/booking/slots/mine` |
| POST | `/api/v1/booking/slots` |
| PUT | `/api/v1/booking/slots/:id` |
| GET | `/api/v1/booking/providers/:id/reviews` |
| GET | `/api/v1/booking/providers/:id/slots` |
| GET | `/api/v1/booking/admin/invoices` |
| GET | `/api/v1/booking/admin/disputes` |
| PUT | `/api/v1/booking/admin/disputes/:id` |
