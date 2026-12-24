# Community and safety • FR-07, FR-08 and FR-15

Use the [local setup](DIRECTORY.md) with V020 applied. See the [community adapters](../docs/endpoints.md#community) for private bookmarks and toggle requests. The disposable demo seeds accounts and locations, never reviews or emergency contacts. **Development terminal OTP only. No SMS.** Use Android Emulator and `flutter run -t lib/main.dart --dart-define=GHORBA_API=http://10.0.2.2:31985`. The no-define prototype is separate.

Use the community tab المجتمع. Synthetic resident 01000000023 asks a question. Peer 01000000025 opens the discussion, votes, replies and can report the question. Admin 01000000022 opens مراجعة البلاغات, begins review, checks the actual target and records any moderation and final decision separately. Restart the reporter's app while the demo server stays running. Check السلامة وبلاغاتي and the public feed. A report is not an emergency service. The safety page directs urgent cases to official channels without listing unverified numbers.

## HTTP

All paths below use `/api/v1/community`, an active phone-verified Bearer session, JSON up to 16 KiB and string resource IDs. Every POST requires a stable Idempotency-Key nonce (1–128 ASCII letters, digits, dot, colon, underscore or hyphen). The server derives a key bound to actor and operation, locks the actor, checks the validated payload digest and commits the original reference atomically. Retry the same intent with the same nonce. Conflicting reuse returns 409.

* GET /posts?governorateId=1 accepts optional neighborhoodId, topic, q and offset. Results are ordered by pinned status, newest time and ID. Search normalizes Arabic alef variants, elongation and vowel marks, matching all terms including short words. Lists return items and next, 20 per page with offsets 0–5000. GET /posts/1 returns post and a page of answers with selected answer first.
* POST /posts accepts `{"governorateId":"1","neighborhoodId":"1","topic":"study","title":"أين المكتبة؟","body":"سؤال تجريبي"}`. Topics are study, housing, transport, services or general. POST /posts/1/answers accepts `{"body":"إجابة تجريبية"}`. Anonymous cards expose content IDs, timestamps, mine, counts and vote state. They omit account IDs, names, phones and email. Public input rejects obvious phone and email patterns. This cannot guarantee detection of deliberately disguised personal information.
* PATCH /items/post/1 accepts title, body and exact version. PATCH /items/answer/1 accepts body and version. Only the author can edit unmarked active content. PUT /items/post/1/vote or /items/answer/1/vote accepts `{"voted":true}` or false. No self-votes. Parent locks serialize answers, votes and reports with moderation.
* POST /reports accepts `{"kind":"post","targetId":"1","category":"misleading","description":"تفاصيل البلاغ"}`. Kinds are post, answer, place, housing, provider, booking or review. Categories are safety, misleading, spam, abuse, other or fake_review (review only). Report from the actual card or detail. Booking requires the authenticated customer or assigned technician. Booking and individual review UI entry points belong to the later booking flow. For review, supply only the precise review ID. The server derives the corresponding provider. No rating changes or review deletion.
* GET /reports lists only the caller's submissions and statuses. GET /queue is admin-only with target context where applicable. Both support status and offset. PUT /queue/1 takes `{"revision":0,"status":"under_review"}` then `{"revision":1,"status":"resolved","reason":"تمت المراجعة"}` or dismissed. V015 generates the fixed start reason بدء المراجعة, assigns timestamps and advances revision. The final reason is required. Internal reasons and reviewer identity stay private.
* Admin PUT /moderate/post/1, /moderate/answer/1 or /moderate/housing/1 takes action, reason, revision and version from the reviewed target. Use hide or restore, delete (terminal soft deletion for posts/answers), pin/unpin for posts and best/unbest for answers. Unmark an existing best before replacing it. Housing restore returns to draft for owner republication. Provider decisions use [directory moderation](DIRECTORY.md). V015/V016 triggers own the immutable history. Only the authenticated actor is supplied. A report decision does not itself change the target.
* 400 invalid fields, 401 inactive or expired session, 403 forbidden, 404 absent or invisible resource, 409 stale state or competing decision, 413 oversized body, 429 rate limited. Reload after conflicts.

Run `npm test` from backend for isolated MySQL including fresh import and V018 replay. The review FK test uses the V012 synthetic completed-booking sequence exclusively in disposable tests. Run `flutter analyze`, `flutter test` and `flutter test --dart-define=GHORBA_API=http://10.0.2.2:31985 test/onboarding_api_test.dart` in mobile. Flutter tests simulate HTTP.

### Local Android evidence

The external review folder `ghorba-phase4` alongside the checkout holds the numbered PNGs. These show only disposable test data.

| Captures | Observed flow |
|---|---|
| 01-launch, 02-login, 03-otp, 04-home-resident | Existing-account OTP sign-in as synthetic resident 01000000023 |
| 05-community, 06-new-question-form, 07-resident-posted | Resident publishes a study question in the active locality |
| 09-peer-login, 10-peer-thread, 11-peer-voted, 13-peer-answer-posted | Peer 01000000025 signs in, votes useful and posts an answer |
| 14-peer-report-form, 15-peer-report-sent, 16-my-reports | Peer reports the resident question and sees it as new in بلاغاتي |
| 17-admin-home, 18-admin-queue, 19-admin-hide-form, 20-admin-hidden | Admin 01000000022 reviews the exact target and hides the question |
| 21-admin-under-review, 22-admin-resolved | Admin starts review and resolves the report with a reason |
| 23-restart-admin, 24-restart-feed-hidden, 25-restart-queue-persisted | Force-stop and relaunch restore the admin session; feed stays hidden and the resolved report stays persisted |
