# Mounted API endpoint inventory

93 explicit method/path declarations in the canonical Express server after the-newst integration. Excludes the static /media/aswan mount and the separate, unmounted tracking-backend prototype. Authentication uses `/auth`. Flutter uses `/api/v1` for other modules. The adapters use `/bookings` and `/community`. Parameterized paths count as one declaration, and distinct methods count separately. This is a source inventory, not an assertion that all routes were exercised by a single test run.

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

## Customer and community adapters (13)

[Shared registration](../backend/routes.js) mounts these authenticated routes alongside the Flutter API. Each adapter shares the matching module's limit of 180 requests per minute per IP. IDs are strings. Lists expose a next offset. Errors use `{"error":{"code":"..."}}`.

| Method | Mounted path |
|---|---|
| POST | `/bookings` |
| GET | `/bookings/my` |
| GET | `/bookings/:id` |
| PATCH | `/bookings/:id` |
| PATCH | `/bookings/:id/cancel` |
| GET | `/community/posts` |
| POST | `/community/posts` |
| GET | `/community/posts/:id` |
| GET | `/community/posts/:id/replies` |
| POST | `/community/posts/:id/replies` |
| POST | `/community/posts/:id/upvote` |
| POST | `/community/posts/:id/bookmark` |
| GET | `/community/bookmarks` |

### [Customer bookings](../backend/bookings.routes.js)

Use the [booking creation fields](../backend/BOOKING.md) and an `Idempotency-Key`. The 32 KiB adapter also accepts `problemCategory` for a single issue tag, `description` for `problemDescription`, and `timingMode` for `urgency`. Supply only one spelling of each. V010 requires an approved provider, an active service, a saved address owned by the customer, a payment method and a nonblank description of at most 200 characters. Scheduled bookings need a real slot ID. Free-form addresses, technician-only requests, day/time labels and client-supplied fees cannot establish these references. Optional `photoUrl` must use HTTPS.

Creation returns 201 with `message` and `booking`. The customer list returns `bookings` and `next`. Detail and update return `booking`. A pending customer may PATCH a single photo with `{"photoUrl":"https://example.invalid/issue.jpg"}`. This writes only the V010 photo attachment. V010's `gh_booking_change` trigger makes terms immutable and rejects same-status updates. Attempting to edit terms returns 409 `immutable_booking_terms`. PATCH cancellation accepts an optional `note` and returns `message` and `booking`. Both PATCH routes return 409 `not_pending` after a transition. Other customers receive 404.

### [Community](../backend/community.routes.js)

Use the [community fields](../backend/COMMUNITY.md) and an `Idempotency-Key` for post and reply creation. Both return 201. The 16 KiB adapter accepts `city` and `district` as active Arabic governorate and neighborhood names in place of IDs. The city defaults to the viewer's governorate. Publishing requires a neighborhood, a title up to 180 characters and a topic. An omitted body defaults to the title. `category` accepts سكن وإيجارات (housing), صنايعية وفنيين (services) or أفضل مطاعم (restaurants). The last topic is specific to this adapter. Listing accepts `search` for `q`, those location and category filters, الكل for all topics, and `offset`.

Lists return `posts` or `replies` with `next`. Detail returns `post`, `replies` and `next`. Posts carry `upvotes_count`, `replies_count`, `is_upvoted` and the viewer's private `is_bookmarked`. Replies use V008 answers. Each empty POST to upvote or bookmark inverts the caller's state. Do not retry a toggle blindly. Check detail first or use the canonical vote PUT for an explicit state. Votes return `isUpvoted` and `upvotesCount`. Bookmarks return `isBookmarked`. The saved list shows only currently visible posts, newest save first.
