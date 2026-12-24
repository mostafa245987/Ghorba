# Requirements traceability - implementation checkpoint cc11bab

Source: Ghorba Mobile Platform SRS, functional table 2-1 and nonfunctional table 2-2 (pages 5-6 of Ghorba_SRS_Final.pdf). This is a source-level audit with prior verified checkpoints, not a claim that final acceptance has concluded. Current local deployment uses actual Express/MySQL with synthetic fixtures, local terminal OTPs and simulated payments. The offline Flutter prototype is separate.

| ID | Priority | Connected implementation and evidence | Boundary / final acceptance |
|---|---|---|---|
| FR-01 | Must | OTP registration/login, governorate, account/address management, session refresh/logout; V003 identity tables. Phase 1 real Android signup and restart. V019 supplies 27 active governorates on a fresh database. | Local terminal OTP, no SMS; exact branded app registered a fictional Aswan resident through the live 27-governorate picker. Relaunch persistence not verified at final checkpoint. |
| FR-02 | Must | Living housing list, rent/furnishing/type/location/distance filters, detail, save, owner publishing/editing; V013. Phase 3 Android publish/save. | Public distance is to neighborhood center; exact address and private text are withheld, no live photo gallery. |
| FR-03 | Must | Reciprocal budget/lifestyle roommate matching and editable privacy-aware profiles (V014). Phase 3 synthetic API and Android checks. | Match cards are anonymous; no roommate-specific direct-contact workflow. |
| FR-04 | Must | Directory categories, provider listings and services, search, admin approval; V005-V007 and V016. Phase 2 backend/Android checks. | Local synthetic coverage, not a national verified directory. |
| FR-05 | Should | Coordinate map with DB-backed category markers, filtering and selected area center. Phase 2 and GUI restoration. | No street tiles/geolocation permission or live GPS integration; manual location/search only. |
| FR-06 | Should | Private expense CRUD, exact decimals, month/category summaries; V014. Phase 3 persistence after app restart. | Final UI smoke pending. |
| FR-07 | Should | Community neighborhood/topic feed, posts, answers, votes, author editing, reports; V008. Phase 4 synthetic Android/Q&A and moderation. | Populated restored community layout needs final Android capture. |
| FR-08 | Must | Reports of housing, provider/place, post/answer, booking and exact review; admin queue and audited moderation. V015-V018. Phase 4 tests for hidden parents, privacy and concurrency. | Full live roles tested at earlier checkpoint; final consolidated smoke pending. |
| FR-09 | Must | Original Home discovery with real selected governorate, search shortcuts, recommendations and saved cards. Phase 2 live; restored GUI checkpoint 9319e03. | Exact branded app showed Aswan Home and an empty Aswan directory with no Cairo fixtures. Demo directory examples in Cairo only. |
| FR-10 | Should | Starter guide checklist, local tips and emergency contacts, completion persistence. V005. Phase 2 real favorite/checklist restart. | Guidance only available where reference rows are seeded. |
| FR-11 | Must | Directory and living search/filter/sort, minimum rating, paging and clear filters. Phase 2 rating fix, Phase 3 stable paging. | Final compact and three-tap usability audit pending. |
| FR-12 | Must | DB-backed service categories, directory cards and detail navigation. Phase 2 / restored Explore design. | Data availability limited to synthetic seed. |
| FR-13 | Should | Interactive coordinate markers navigate to live details. Phase 2 and 9319e03 marker verification. | Street-tile, GPS and map SDK permission workflow not implemented. |
| FR-14 | Must | Provider details, rating/reviews, availability, service prices and booking action, owner-scoped profile. Phase 5 full booking/payment lifecycle. | Public contact information deliberately minimized; booking opens participant-only chat. |
| FR-15 | Should | Safety guidance, report category/description and admin review. V005/V015-V018, Phase 4. | Emergency guidance requires supplied reference records; no emergency dispatch integration. |
| FR-16 | Must | Original Arabic bottom navigation, active section, protected session navigation. 9319e03 visual restoration and widget checks. | Final branded Home and Explore navigation observed. Full screen-by-screen accessibility walkthrough remains pending. |

## Additional implemented workflows

Booking requests, provider slot capacity and reservations, state transitions, participant messages, coordinate tracking, arrival PIN verification, itemized invoices, simulated cash/Instapay settlement, warranty claims, reviews, disputes, admin refund and audit. Phase 5 real synthetic lifecycle verified through app restart; Phase 6A independently tested capacity, HMAC PIN, accounting rounding and sanitized reviews. No physical payment, GPS sensor or external SMS service is connected.

## Nonfunctional requirements

| ID | Current evidence | Not yet certified |
|---|---|---|
| NFR-01 | OTP-only design (no password field), keyed one-time challenge digests, hashed session credentials, role/ownership checks, rate limits, origin checks, bounded bodies, transactions, Android secure refresh storage. | Production SMS, external security assessment and deployment hardening. |
| NFR-02 | V017 database-only 10,000-record SQL benchmarks met the 2.5 s target in the original controlled single-session runs. | End-to-end API/client performance and concurrent users on actual hardware. |
| NFR-03 | Guided entry/search/details with restored original shortcuts and navigation. | Systematic three-tap acceptance for all relevant entry points. |
| NFR-04 | Android API 37 emulator verified; Flutter platform project present. | Android 8 and iOS 14 actual-device tests, iOS build. |
| NFR-05 | Reused original Arabic cards/brand styles and consistent tab controls; widget and emulator checkpoints. | Final screen-by-screen QA with new logo. |
| NFR-06 | Compact 320×568 1.6x RTL widget checks at prior checkpoints. | Full accessibility audit, TalkBack/VoiceOver and all screens at large text. |
| NFR-07 | Explicit error/retry states, session refresh/revocation checks, stale-answer and mutation handling, owner-authorized state transitions. | Hosted availability and long-running failure recovery. |

## Acceptance evidence policy

Previous independent checkpoints: 55 backend checks, 45 Flutter checks and clean analysis at Phase 6A. Final independent source verification at 43fb0ac: 57 backend passes, 37 default Flutter passes (9 API-mode skips), 9 separate API-mode passes, zero failures and zero analyzer issues. The latter two sets total 46 unique Flutter tests. The subsequent dac0c43 commit reorganized database files only; all 19 migration files, 12 SQL probes, ERD and dictionary remained byte-identical, and SQL streams from all 11 emission modes matched exactly. Earlier Android walkthroughs used real synthetic data with local API/MySQL. The branded APK at a38215a built and installed successfully. Final Android smoke passed local OTP registration for a fictional Aswan resident, 27 unique API governorate IDs and non-Cairo directory isolation; restart persistence could not be rechecked because the emulator exited during relaunch. See [final smoke evidence](final-smoke/README.md). Evidence must distinguish actual Android/API behavior from mocked widgets or isolated SQL tests. No real SMS or payments; no credentials, OTPs or private test data should be published.
