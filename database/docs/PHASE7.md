# Ghorba • database acceptance through V017

> Historical phase notes. Run commands from the database directory; see [current folder layout](../README.md#folder-layout), [ERD](../erd/Ghorba.drawio), and [SQL tests](../tests/).

## What is in this release

Database only. The local db/identity branch continues from 1b1f6a66dde49235031393077b5a458333159933. Earlier migrations V001–V014 retain their original bytes. Run through emit.sh only. The current dictionary and editable diagram supersede earlier phase snapshots. Earlier implementation logs are retained to trace decisions.

| Object | Count |
|---|---:|
| Applied migrations | 17 |
| Base tables / columns | 55 / 484 |
| Foreign keys / column pairs | 97 / 132 |
| Index definitions including primary and implicit / index parts | 212 / 376 |
| Enforced CHECK constraints | 92 |
| Triggers | 72 |
| Views / view columns | 9 / 66 |

**DICTIONARY.md** is generated from actual MySQL INFORMATION_SCHEMA rows. **Ghorba.drawio** has one overview followed by 14 domain pages. Each child table appears in full on its own domain page. Grey parent boxes repeat only referenced columns. PK means primary, U marks membership in one or more unique keys, FK marks references, and ? means nullable. Follow arrows toward the parent. Composite column order, full type, indexes, trigger names and checks are in the dictionary. All 97 edge IDs, sources and targets were compared to the exported FK catalog. XML structure was checked without opening the Draw.io application.

## Moderation design and limits

**V015.** Each report has a non-null reporter and exactly one real FK to a provider, place, community post, answer, service booking or housing listing. A booking reporter must be a participant. New records begin open. An active recorded admin takes a report under review, then an active recorded admin resolves or dismisses it with a substantive note. The database owns the revision, review and decision times. The report cannot be retargeted, rewritten, deleted or reopened. A reviewer may change at the final step. Each transition creates one report audit row. Place and booking reports use their report reference for audit, not a generic unvalidated ID.

**V016.** Earlier direct changes to provider approval, pinning, answer selection and hiding did not uniformly require an audit. Existing history also allowed edits. This forward migration adds next-revision checks, an active admin reference, reason and atomic logs for changes to provider verification or criminal-record flags, post visibility or pin, answer visibility or best flag, and entry to or exit from hidden housing state. A provider must start pending and unverified. An initial community post or answer starts active without a pin or best flag. New housing cannot start hidden. Ordinary publication, renting and archiving remain distinct from hiding. Existing historical states stay at revision zero with no invented actor or retroactive decision. Existing provider history rows retain null moderation_revision. New verification status changes also append a linked immutable provider history row. Direct alteration or deletion of audit rows, verification history and outbox delivery attempts is rejected. Disabling a referenced admin preserves history. Prior admin-role FKs may block role reassignment.

**Operations.** Set moderator_id, moderation_reason and moderation_revision = moderation_revision + 1 on each protected update. Use a predicate on the expected old revision. Unpin a post or clear a best flag when hiding it. A combined pin and visibility change is one audit event containing both old and new values. Explicitly supply the authenticated actor and current reason on every action. The DB validates the recorded identity, not who submitted it. A report decision does not automatically hide a target. To combine actions, lock the report then target, perform both writes in a single transaction and roll back the entire transaction on error. Tests cover this with a savepoint. Keep direct INSERT/UPDATE/DELETE on audit and derived history tables unavailable to ordinary callers. Row triggers are not protection against privileged table replacement, TRUNCATE or schema edits. No server-side authentication or grants were installed.

## Reference data and product decisions

V017 only imports five directory labels, slugs and icon identifiers from [the checked-in category constants](https://github.com/mostafa245987/Ghorba/blob/26e5c1a1197bf3e665c739a3b8df0a7a2b67c847/src/storage/mock_data.dart#L248-L290). The order follows that list. Restaurants, hospitals, pharmacies and supermarket are local-place categories. Technicians is a provider-service category. Housing uses its own domain. These are source-backed interface terms, not evidence of real operating hours or vendor verification. Existing slugs are preserved. No student names, emergency numbers, public contacts, coordinates, provider identities or real customer data were inferred. A verified directory, Egyptian location catalog and emergency dataset remain prerequisites for live content. The earlier UTC_DATE housing expiry policy remains provisional pending a Cairo calendar decision. Existing payment and funding assumptions remain simulation-only.

## Requirement traceability

| Scope | Physical records | Acceptance evidence |
|---|---|---|
| FR-01 / NFR-01 identity | users, governorates, neighborhoods, user_addresses, otp_verifications, auth_sessions, session_refresh_tokens | tests.sql verifies shape, ownership keys, Arabic text and challenge uniqueness. No caller authentication. |
| FR-02 housing | housing_listings, housing_media, saved_housing_listings, public_housing | tests-phase6.sql, tests-phase7.sql, benchmark.sql |
| FR-03 roommate comparison | roommate_profiles, lifestyle_tags, roommate_profile_tags, visible_roommates | tests-phase6.sql verifies budgets, reciprocal quiet ranges, traits and visibility |
| FR-04, FR-12, FR-14 service discovery | service_categories, service_providers, provider_services, provider_portfolio_media, provider_search_documents, provider_verification_history, provider_reviews | tests-phase2.sql, tests-guards.sql, tests-phase5.sql, tests-phase7.sql |
| FR-05, FR-13 map | places and provider/housing SRID 4326 points | tests-phase2.sql and tests-phase6.sql check coordinate order, bounds and radius. No UI map test. |
| FR-06 expenses | budget_categories, budget_items and two monthly views | tests-phase6.sql tests exact sums by year, owner, month and category |
| FR-07 community | community_posts, community_answers, post_votes, answer_votes and visibility views | tests-phase3.sql and tests-phase7.sql |
| FR-08, FR-15 safety | moderation_reports, moderation_audit_logs, emergency_contacts | tests-phase7.sql exercises all six targets, audit, history and rollback. tests-phase2.sql uses a dummy contact. |
| FR-09, FR-10 home and guide | local_tips, starter_checklist_items, user_checklist_progress, saved_places, saved_providers | tests-phase2.sql covers persistence and locality. Discovery composition is deferred. |
| FR-11 / NFR-02 search | four normalized FULLTEXT indexes, directory and locality indexes | benchmark.sql, raw timings and scope below |
| FR-16, NFR-03 to NFR-07 | Flutter navigation, accessibility, compatibility and retry presentation | No app work in this database release |
| Booking extension | provider_slots, slot_reservations, service_bookings, booking_photos, booking_pins, booking_tracking, booking_status_history, booking_messages | tests-phase4.sql at V010, tests-guards.sql after V011. Ownership, expiry, capacity, participant shape, snapshots and transitions |
| Financial extension | invoices, invoice_line_items, promotions, promotion_redemptions, payment_transactions, payment_disputes, warranties, provider_earnings_ledger, provider_reviews | tests-phase5.sql after V012. Exact totals, scoped retry conflict, free settlement, disputes, full refunds, warranty clock, aggregate rollback |
| Infrastructure | schema_migrations, idempotency_requests, outbox_events, outbox_delivery_attempts | runner controls, tests.sql and tests-phase7.sql |

## Reproduction and evidence

Use a fresh private laboratory with MySQL Community 8.4.13, Bash and sha256sum as in README.md. capture.sh uses a dedicated private export subdirectory per isolated run. No network or socket listener opens. MySQL creates the test data directory with insecure initialization. Never reuse these directories as running servers. Do not mix synthetic checks with deployment. The apply mode emits schema and reference rows only. A separate sentinel is created after metadata export and is excluded from totals.

```bash
bash scripts/offline.sh lock-zero lock-null checksum phase6
bash scripts/capture.sh apply
bash scripts/capture.sh check
bash scripts/capture.sh check
bash scripts/capture.sh benchmark
(cd evidence && sha256sum -c SHA256SUMS && sha256sum SHA256SUMS)
```

Both fresh final cumulative runs reached their completion sentinel. Each runs the prior slices at the correct versions, then replays V001–V017 and checks the recorded timestamps. **266 expected rejection cases per run** = 23 foundation + 31 directory + 23 community + 45 scheduling + 9 eligibility + 53 simulated finance + 39 housing and budget + 43 moderation. These are SQL assertion cases, not 266 concurrent sessions or 266 distinct test files. Controls also rejected injected 0/NULL lock returns with 1242 before helper DDL and an altered V002 checksum with 1644. Regression fixtures test historical snapshots and financial reversal without committing financial records. Moderation writes roll back, while earlier synthetic discovery fixtures persist only in disposable directories.

The schema-only and cumulative runs produced the same physical metadata SHA-256 fingerprint, **df146eb5e6b04b3e5947a56e463db486599fd0b66a6465b5266d884d4c25db7c**. This is the digest of the sorted SHA256SUMS manifest over eight ordered JSONL exports. It covers engine, columns, indexes, foreign keys and rules, checks, views and trigger bodies. It excludes table contents, runtime statistics, deployment grants, accounts and auto-increment positions. Use the same MySQL version and schema name when comparing. The timings file is separate. No checksum migration history has been edited.

## Search measurements

MySQL 8.4.13, offline initialization, one session and one query at a time. benchmark.sql adds exactly 10,000 synthetic rows per domain on top of the small test fixtures, including 10,000 provider search documents. All additions use a single locality and every tenth inserted row contains the target word. Search returns 20 ordered IDs per sample through an outer count, with no API serialization, result rendering or network delivery. SQL uses SYSDATE(6) before and after the SELECT, and aborts if time fails to advance or a page has fewer than 20 hits. The first call is listed separately. Samples 1–20 are interleaved and percentiles use nearest rank. The first call is not a controlled cold-cache run. Raw TSV columns are domain, zero-based sample, microseconds and returned count.

| Domain | First ms | p50 ms | p95 ms | Max ms | Warm samples ≥ 2500 ms |
|---|---:|---:|---:|---:|---:|
| community | 109.067 | 75.53 | 99.154 | 118.882 | 0 |
| housing | 12.129 | 8.168 | 11.521 | 13.095 | 0 |
| places | 4.586 | 3.971 | 5.971 | 7.516 | 0 |
| providers | 8.474 | 6.042 | 9.438 | 26.023 | 0 |

All 84 samples met the 2.5-second threshold in this limited run. Providers use approved/category filters and rating order. Places use category and verification/rating order. Community and housing join visibility views and sort by pin/time or rent. The terms are كهرباء, صيدلية, مواصلات and استوديو. No concurrent-load, connected latency, arbitrary term mix, guaranteed index selection or API/mobile performance claim follows. Re-run under expected workload before production.

## Connected-only follow-up

The earlier socket setup returned Operation not permitted. The two-client scripts below are supplied but not executed. Use a separately authorized isolated server and fresh empty ghorba_test_a only. Never start an offline initialization directory as a live server. The client configuration should point only to the disposable instance.

```bash
set -euo pipefail
bash emit.sh check | mysql --defaults-file="$TEST_CNF" --skip-reconnect ghorba_test_a
# Session A
mysql --defaults-file="$TEST_CNF" --skip-reconnect --unbuffered ghorba_test_a < tests/concurrency-a.sql
# Session B in another terminal as soon as A prints the prompt
mysql --defaults-file="$TEST_CNF" --skip-reconnect ghorba_test_a < tests/concurrency-b.sql
```

Session A holds the report update for 20 seconds. B must block then affect zero rows. Its final assertion requires exactly one report audit. Recreate the synthetic schema for another run. This is a reproducible contention probe, not evidence for all simultaneous writes. Connected lock races, independent snapshot isolation, retry under deadlocks, simultaneous payment/refund requests and multi-client benchmarks remain unverified.
