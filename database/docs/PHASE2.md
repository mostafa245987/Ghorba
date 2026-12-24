# Database log • Phase 2

> Historical phase notes. Run commands from the database directory; see [current folder layout](../README.md#folder-layout), [ERD](../erd/Ghorba.drawio), and [SQL tests](../tests/).

## Changes and relationships

24 business and infrastructure tables in total, including schema_migrations. V005 adds four tables, V006 eight and V007 one. The five editable pages in Ghorba.drawio show all 31 physical foreign keys. Arrows point to parent tables. A repeated table on different pages is the same table. Labels identify the first child column. See the full declarations below for composite keys, nullability and indexes. All new tables inherit the explicit InnoDB, utf8mb4 and utf8mb4_unicode_ci conventions of the migrations.

| Version | Table | Purpose and rules |
|---|---|---|
| V005 | emergency_contacts | Ordered governorate contacts accept short dialing codes. |
| V005 | starter_checklist_items | Ordered required or optional regional tasks. Route names are data only. |
| V005 | user_checklist_progress | One row per user and item. Completion requires a timestamp. Item and governorate match. Historical progress survives changes to a user’s home. |
| V005 | local_tips | Governorate-wide tips allow a null neighborhood. A supplied neighborhood must belong to that governorate. |
| V006 | service_categories | Stable ASCII slugs and two kinds. Composite key blocks cross-kind use. |
| V006 | service_providers | One profile per provider account. EGP inspection fee, verification metadata, availability and SRID 4326 point. Nonapproved profiles must be offline. |
| V006 | provider_verification_history | Distinct old and new states with reason and admin reference. |
| V006 | provider_services | Price list in EGP. Provider plus offering key supports future ownership checks. |
| V006 | provider_portfolio_media | Captioned media references ordered by creation time. |
| V006 | places | Place-only category and valid locality. Ratings are summary data with no external feed included. |
| V006 | saved_providers, saved_places | Separate user and target keys prohibit duplicates and dangling saves. |
| V007 | provider_search_documents | One versioned search projection per provider when populated. |
| V007 | service_providers, places | Adds rating fields, composite directory and spatial indexes, place search text and full-text index. |

## Decisions and limits

- V006 indexes users(user_id,role). Constant role checks and composite references require provider ownership and admin decision references. This also restricts role changes while references exist. The database cannot identify the real human submitting a valid admin ID. Later authorization must authenticate the actor, check status and permissions, atomically record decisions and history, and restrict history edits. These are not RBAC tests.
- A pending profile has no decision metadata. For approved, rejected or suspended profiles verified_at and verified_by_admin_id describe the latest decision. Criminal record verification is a flag only.
- Provider averages derive from integer sum and count, with zero for no reviews. At most one review per completed job is assumed for the count bound. Transactional maintenance and reconciliation against future review rows remain outside this phase.
- Place search text updates automatically. Provider display name, bio and published offering text are projection inputs. Future writes must refresh the three inputs and source_version transactionally. The generated text folds أ إ آ to ا and removes tatweel and common vowel marks. Apply the same normalization to queries. No stemming, token-length tuning or benchmark claims.
- The synthetic data in tests-phase2.sql uses placeholder accounts, 000, an invalid media domain and illustrative points. It commits in a disposable schema for MATCH checks. It is not a source of public emergency or contact information.

## Verification ledger

MySQL Community 8.4.13 offline initialization. Before Phase 2, two fresh foundation replays passed the unchanged 23 rejection cases each. Simulated lock returns 0 and NULL each stopped with 1242 before helper DDL. A wrong checksum stopped with 1644. A separate schema-only V001–V007 application passed. Two fresh cumulative runs then passed all 54 rejection cases each plus positive controls. No live contention test was possible because Unix sockets were denied in the cloud computer. No API, UI, authorization, production data, hosting, later modules or 10k load benchmarks were involved.

Phase 2 tests expect these specific MySQL failures. A different error aborts the suite.

| Case | MySQL error | Rejected operation |
|---|---:|---|
| 1 | 1452 | `UPDATE local_tips SET neighborhood_id=2` |
| 2 | 1452 | `UPDATE user_checklist_progress SET governorate_id=2` |
| 3 | 1062 | `INSERT INTO user_checklist_progress(user_id,checklist_item_id,governorate_id) VALUES(1,1,1)` |
| 4 | 3819 | `UPDATE user_checklist_progress SET completed_at=NULL` |
| 5 | 3819 | `UPDATE emergency_contacts SET phone_number='abc'` |
| 6 | 1452 | `UPDATE service_providers SET neighborhood_id=2` |
| 7 | 1452 | `UPDATE places SET governorate_id=2` |
| 8 | 1452 | `UPDATE service_providers SET category_id=2` |
| 9 | 1452 | `UPDATE places SET category_id=1` |
| 10 | 3819 | `UPDATE places SET category_id=1,category_kind='provider_service'` |
| 11 | 1452 | `UPDATE service_providers SET user_id=1` |
| 12 | 3819 | `UPDATE service_providers SET user_id=1, owner_role='user'` |
| 13 | 1452 | `UPDATE service_providers SET verified_by_admin_id=1` |
| 14 | 3819 | `UPDATE service_providers SET verified_at=NULL` |
| 15 | 3819 | `UPDATE service_providers SET verification_status='suspended'` |
| 16 | 1452 | `UPDATE provider_verification_history SET actor_admin_id=2` |
| 17 | 3819 | `UPDATE provider_verification_history SET new_status=previous_status` |
| 18 | 3819 | `UPDATE service_providers SET inspection_fee=-1` |
| 19 | 3819 | `UPDATE provider_services SET indicative_price=-1` |
| 20 | 1062 | `INSERT INTO saved_places(user_id,place_id) VALUES(1,1)` |
| 21 | 1062 | `INSERT INTO saved_providers(user_id,provider_id) VALUES(1,1)` |
| 22 | 1452 | `INSERT INTO saved_providers(user_id,provider_id) VALUES(1,99)` |
| 23 | 1452 | `INSERT INTO saved_places(user_id,place_id) VALUES(1,99)` |
| 24 | 3819 | `UPDATE service_providers SET rating_sum=11` |
| 25 | 3819 | `UPDATE service_providers SET rating_sum=1` |
| 26 | 3819 | `UPDATE service_providers SET completed_jobs_count=1` |
| 27 | 3819 | `UPDATE places SET avg_rating=5.01` |
| 28 | 3819 | `UPDATE places SET reviews_count=0` |
| 29 | 3819 | `UPDATE provider_search_documents SET source_version=0` |
| 30 | 3617 | `UPDATE places SET location=ST_GeomFromText('POINT(31 91)',4326,'axis-order=long-lat')` |
| 31 | 3616 | `UPDATE service_providers SET location=ST_GeomFromText('POINT(181 30)',4326,'axis-order=long-lat')` |

Additional positive checks cover unchanged migration timestamps, a 4.50 rating, longitude and latitude ordering, exact normalized Arabic bytes and two Arabic full-text lookups after commit.

## Physical dictionary supplement

The following SQL extracts document fields, keys, indexes and constraints. Use the migration runner for execution. V006 also adds the unique role pair on users. V007 extends the V006 structures.

### V005

```sql
CREATE TABLE emergency_contacts (
  contact_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  governorate_id BIGINT UNSIGNED NOT NULL,
  title_ar VARCHAR(140) NOT NULL,
  phone_number VARCHAR(20) CHARACTER SET ascii NOT NULL,
  category VARCHAR(60) NOT NULL,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  INDEX(governorate_id, sort_order),
  FOREIGN KEY(governorate_id) REFERENCES governorates(governorate_id),
  CHECK (TRIM(title_ar)<>'' AND REGEXP_LIKE(phone_number,'^[+]?[0-9]{3,15}$'))
);
CREATE TABLE starter_checklist_items (
  checklist_item_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  governorate_id BIGINT UNSIGNED NOT NULL,
  title_ar VARCHAR(160) NOT NULL,
  description_ar TEXT NOT NULL,
  priority ENUM('required','optional') NOT NULL,
  linked_route VARCHAR(128),
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE(governorate_id,checklist_item_id),
  INDEX(governorate_id,sort_order),
  FOREIGN KEY(governorate_id) REFERENCES governorates(governorate_id),
  CHECK (TRIM(title_ar)<>'' AND TRIM(description_ar)<>'')
);
CREATE TABLE user_checklist_progress (
  user_id BIGINT UNSIGNED NOT NULL,
  checklist_item_id BIGINT UNSIGNED NOT NULL,
  governorate_id BIGINT UNSIGNED NOT NULL,
  is_completed BOOLEAN NOT NULL DEFAULT FALSE,
  completed_at DATETIME(6),
  PRIMARY KEY(user_id,checklist_item_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(governorate_id,checklist_item_id) REFERENCES starter_checklist_items(governorate_id,checklist_item_id),
  CHECK (is_completed IN (0,1) AND is_completed=(completed_at IS NOT NULL))
);
CREATE TABLE local_tips (
  tip_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED,
  title_ar VARCHAR(160) NOT NULL,
  body_ar TEXT NOT NULL,
  author_label VARCHAR(100) NOT NULL,
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  INDEX(governorate_id,neighborhood_id,updated_at),
  FOREIGN KEY(governorate_id) REFERENCES governorates(governorate_id),
  FOREIGN KEY(governorate_id,neighborhood_id) REFERENCES neighborhoods(governorate_id,neighborhood_id),
  CHECK (TRIM(title_ar)<>'' AND TRIM(body_ar)<>'')
);
```

### V006

```sql
ALTER TABLE users ADD UNIQUE KEY uq_user_role(user_id,role);
CREATE TABLE service_categories (
  category_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slug VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
  name_ar VARCHAR(100) NOT NULL,
  icon_key VARCHAR(80) NOT NULL,
  category_kind ENUM('provider_service','local_place') NOT NULL,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE(category_id,category_kind),
  INDEX(category_kind,sort_order),
  CHECK (TRIM(name_ar)<>'' AND REGEXP_LIKE(slug,'^[a-z0-9]+(-[a-z0-9]+)*$'))
);
CREATE TABLE service_providers (
  provider_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL UNIQUE,
  owner_role ENUM('user','provider','admin') NOT NULL DEFAULT 'provider',
  category_id BIGINT UNSIGNED NOT NULL,
  category_kind ENUM('provider_service','local_place') NOT NULL DEFAULT 'provider_service',
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED NOT NULL,
  location POINT NOT NULL SRID 4326,
  bio_ar TEXT NOT NULL,
  inspection_fee DECIMAL(10,2) NOT NULL,
  emergency_available BOOLEAN NOT NULL DEFAULT FALSE,
  verification_status ENUM('pending','approved','rejected','suspended') NOT NULL DEFAULT 'pending',
  verified_by_admin_id BIGINT UNSIGNED,
  verifier_role ENUM('user','provider','admin') NOT NULL DEFAULT 'admin',
  verified_at DATETIME(6),
  criminal_record_verified BOOLEAN NOT NULL DEFAULT FALSE,
  availability_status ENUM('available','busy','offline') NOT NULL DEFAULT 'offline',
  avg_eta_minutes SMALLINT UNSIGNED,
  cover_image_url VARCHAR(1024),
  FOREIGN KEY(category_id,category_kind) REFERENCES service_categories(category_id,category_kind),
  FOREIGN KEY(governorate_id,neighborhood_id) REFERENCES neighborhoods(governorate_id,neighborhood_id),
  FOREIGN KEY(user_id,owner_role) REFERENCES users(user_id,role),
  FOREIGN KEY(verified_by_admin_id,verifier_role) REFERENCES users(user_id,role),
  CHECK (owner_role='provider' AND verifier_role='admin' AND category_kind='provider_service'),
  CHECK (inspection_fee>=0 AND emergency_available IN (0,1) AND criminal_record_verified IN (0,1)),
  CHECK ((verification_status='pending' AND verified_by_admin_id IS NULL AND verified_at IS NULL) OR
    (verification_status<>'pending' AND verified_by_admin_id IS NOT NULL AND verified_at IS NOT NULL)),
  CHECK (verification_status='approved' OR availability_status='offline')
);
CREATE TABLE provider_verification_history (
  decision_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  provider_id BIGINT UNSIGNED NOT NULL,
  actor_admin_id BIGINT UNSIGNED NOT NULL,
  actor_role ENUM('user','provider','admin') NOT NULL DEFAULT 'admin',
  previous_status ENUM('pending','approved','rejected','suspended') NOT NULL,
  new_status ENUM('pending','approved','rejected','suspended') NOT NULL,
  reason VARCHAR(500) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX(provider_id,created_at,decision_id),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  FOREIGN KEY(actor_admin_id,actor_role) REFERENCES users(user_id,role),
  CHECK (actor_role='admin' AND previous_status<>new_status AND TRIM(reason)<>'')
);
CREATE TABLE provider_services (
  provider_service_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  provider_id BIGINT UNSIGNED NOT NULL,
  service_name_ar VARCHAR(160) NOT NULL,
  indicative_price DECIMAL(10,2) NOT NULL,
  price_note_ar VARCHAR(300),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  UNIQUE(provider_id,provider_service_id),
  INDEX(provider_id,is_active),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  CHECK (indicative_price>=0 AND is_active IN (0,1) AND TRIM(service_name_ar)<>'')
);
CREATE TABLE provider_portfolio_media (
  media_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  provider_id BIGINT UNSIGNED NOT NULL,
  image_url VARCHAR(1024) NOT NULL,
  caption_ar VARCHAR(250),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX(provider_id,created_at),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  CHECK (TRIM(image_url)<>'')
);
CREATE TABLE places (
  place_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  category_id BIGINT UNSIGNED NOT NULL,
  category_kind ENUM('provider_service','local_place') NOT NULL DEFAULT 'local_place',
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED NOT NULL,
  location POINT NOT NULL SRID 4326,
  name_ar VARCHAR(160) NOT NULL,
  address_ar VARCHAR(300) NOT NULL,
  phone_number VARCHAR(20),
  is_open_24h BOOLEAN NOT NULL DEFAULT FALSE,
  opening_hours_ar VARCHAR(200),
  is_verified BOOLEAN NOT NULL DEFAULT FALSE,
  badge_text_ar VARCHAR(100),
  image_url VARCHAR(1024),
  FOREIGN KEY(category_id,category_kind) REFERENCES service_categories(category_id,category_kind),
  FOREIGN KEY(governorate_id,neighborhood_id) REFERENCES neighborhoods(governorate_id,neighborhood_id),
  CHECK (category_kind='local_place' AND TRIM(name_ar)<>'' AND TRIM(address_ar)<>''),
  CHECK (is_verified IN (0,1) AND is_open_24h IN (0,1))
);
CREATE TABLE saved_providers (
  user_id BIGINT UNSIGNED NOT NULL,
  provider_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY(user_id,provider_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id)
);
CREATE TABLE saved_places (
  user_id BIGINT UNSIGNED NOT NULL,
  place_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY(user_id,place_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(place_id) REFERENCES places(place_id)
);
```

### V007

```sql
ALTER TABLE service_providers
  ADD rating_sum BIGINT UNSIGNED NOT NULL DEFAULT 0,
  ADD reviews_count INT UNSIGNED NOT NULL DEFAULT 0,
  ADD completed_jobs_count INT UNSIGNED NOT NULL DEFAULT 0,
  ADD avg_rating DECIMAL(3,2) GENERATED ALWAYS AS
    (IF(reviews_count=0,0,ROUND(rating_sum/reviews_count,2))) STORED,
  ADD CHECK (rating_sum BETWEEN reviews_count AND 5*reviews_count AND reviews_count<=completed_jobs_count),
  ADD INDEX provider_filter(governorate_id,neighborhood_id,category_id,availability_status,avg_rating DESC),
  ADD INDEX approved_directory(verification_status,governorate_id,category_id,avg_rating DESC,provider_id),
  ADD SPATIAL INDEX provider_geo(location);
ALTER TABLE places
  ADD reviews_count INT UNSIGNED NOT NULL DEFAULT 0,
  ADD avg_rating DECIMAL(3,2) NOT NULL DEFAULT 0,
  ADD CHECK ((reviews_count=0 AND avg_rating=0) OR (reviews_count>0 AND avg_rating BETWEEN 1 AND 5)),
  ADD search_ar TEXT GENERATED ALWAYS AS (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CONCAT(name_ar,' ',address_ar),'أ','ا'),'إ','ا'),'آ','ا'),'ـ',''),'ً',''),'ٌ',''),'ٍ',''),'َ',''),'ُ',''),'ِ',''),'ّ',''),'ْ','')) STORED,
  ADD INDEX place_filter(governorate_id,neighborhood_id,category_id,is_verified,avg_rating DESC),
  ADD SPATIAL INDEX place_geo(location),
  ADD FULLTEXT INDEX place_words(search_ar);
CREATE TABLE provider_search_documents (
  provider_id BIGINT UNSIGNED PRIMARY KEY,
  display_name_ar VARCHAR(160) NOT NULL,
  bio_ar TEXT NOT NULL,
  services_ar TEXT NOT NULL,
  search_ar MEDIUMTEXT GENERATED ALWAYS AS (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CONCAT(display_name_ar,' ',bio_ar,' ',services_ar),'أ','ا'),'إ','ا'),'آ','ا'),'ـ',''),'ً',''),'ٌ',''),'ٍ',''),'َ',''),'ُ',''),'ِ',''),'ّ',''),'ْ','')) STORED,
  source_version BIGINT UNSIGNED NOT NULL,
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  FULLTEXT INDEX provider_words(search_ar),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  CHECK (source_version>0 AND TRIM(display_name_ar)<>'')
);
```
