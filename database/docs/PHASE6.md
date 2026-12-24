# Phase 6 • Housing, roommate search and personal budgets

> Historical phase notes. Run commands from the database directory; see [current folder layout](../README.md#folder-layout), [ERD](../erd/Ghorba.drawio), and [SQL tests](../tests/).

The database-only additions follow ee97cf24fdbd934e41727fe2425f7fe175f36fbc on db/identity. V001–V012 remain unchanged. V013–V014 add 8 tables, 11 foreign keys and four invoker views. The cumulative schema contains 53 tables, 79 FKs, 47 triggers and 9 views. The last two pages of Ghorba.drawio show the new relationships. Blue boxes abbreviate existing parents.

## V013 • Housing

- **housing_listings** records a registered owner, a real governorate/neighborhood pair, a positive monthly EGP rent, furnishing and property type, optional dimensions, inclusive dates and a private geographic position. New records default to draft. A zero bedroom count can represent a studio. The stable listing_id is available for the future moderation FK. No reporting tables are installed here.
- **housing_media** requires a valid listing and a unique position per listing. Use explicit positions for subsequent media. **saved_housing_listings** prevents duplicate user/listing pairs. Join saved records to public_housing for discovery because a save can outlive publication.
- **public_housing** includes only published, unexpired offers by active accounts. Future start dates remain discoverable. Filter by available_from and available_until for a particular move date. This provisional read policy uses UTC_DATE for the expiration cutoff. Confirm the desired Cairo calendar boundary before integration.
- Owner IDs, private address, precise point, descriptions and raw media locations stay outside the public view. Exposed titles still require content review. Future reads must validate media and strip metadata, restrict exact locations and avoid fine-grained distance leakage. Server access must enforce ownership, identity and publication decisions. An invoker view alone does not authorize a caller.
- The generated search field combines title and description, folds Alef variants and removes common vowel marks and tatweel. Use the same normalization for query text. A match can reveal terms in the description, so review descriptions for private information before publication. The SRID 4326 SPATIAL index supports bounding candidates. Always follow candidate filtering with geographic distance in metres. For the synthetic Cairo point below the fixed box contains a 500 m circle. Calculate a conservative, latitude-aware box for each real query.

```sql
SET @p=ST_GeomFromText('POINT(31.25 30.05)',4326,'axis-order=long-lat');
SET @box=ST_GeomFromText('POLYGON((31.23 30.03,31.27 30.03,31.27 30.07,31.23 30.07,31.23 30.03))',4326,'axis-order=long-lat');
SELECT p.listing_id,p.title_ar,p.rent_price
FROM housing_listings h JOIN public_housing p USING(listing_id)
WHERE p.governorate_id=1 AND p.neighborhood_id=1
  AND MATCH(h.search_ar) AGAINST('+ايجار +شقة' IN BOOLEAN MODE)
  AND MBRContains(@box,h.location) AND ST_Distance(h.location,@p)<=500
ORDER BY p.rent_price,p.listing_id LIMIT 25;
```

## V014 • Roommates

**roommate_profiles** allows one profile per account. The locality pair is the desired locality. The budget range is in EGP, quiet levels are 1 through 5, and the desired quiet range is inclusive. Visibility defaults to private. **lifestyle_tags** is a normalized vocabulary. **roommate_profile_tags** supports the same trait as both self-description and preference while prohibiting duplicate roles. **visible_roommates** exposes structured matching fields only for visible profiles of active users. Do not expose the base table, private notes, tag junction, user ID or preferred ranges directly.

The tested sample below uses the same locality, overlapping budgets, reciprocal quiet preferences, a move-in difference of up to 14 days and a shared desired trait. These matching filters are an illustrative query, not a mandatory preference policy. The strict trait clause excludes seekers without preferences. Replace the fixture account ID with the authenticated active user. Do not accept a caller-supplied identity.

```sql
SELECT v.profile_id
    FROM roommate_profiles me
    JOIN visible_roommates v ON v.profile_id<>me.profile_id AND v.governorate_id=me.governorate_id AND v.neighborhood_id=me.neighborhood_id
    JOIN roommate_profiles candidate ON candidate.profile_id=v.profile_id
    WHERE me.user_id=1 AND me.visibility='visible'
      AND v.budget_min<=me.budget_max AND v.budget_max>=me.budget_min
      AND v.quiet_level BETWEEN me.preferred_quiet_min AND me.preferred_quiet_max
      AND me.quiet_level BETWEEN candidate.preferred_quiet_min AND candidate.preferred_quiet_max
      AND ABS(DATEDIFF(v.move_in_date,me.move_in_date))<=14
      AND EXISTS(SELECT 1 FROM roommate_profile_tags want JOIN roommate_profile_tags trait ON trait.tag_id=want.tag_id
        WHERE want.profile_id=me.profile_id AND want.tag_role='preferred' AND trait.profile_id=v.profile_id AND trait.tag_role='self');
```

## V014 • Private budget

**budget_categories** is a shared vocabulary. **budget_items** records positive DECIMAL(10,2) EGP amounts with a calendar date and an optional private note. The indexes support owner/date and owner/category/date ranges. **budget_monthly_totals** and **budget_monthly_categories** keep owners separate in grouping and use YYYYMM keys. Neither view implements row-level security. Grant no direct app-client SQL access. A later authenticated service must bind user_id on every read, update and delete. Supply decimal strings with no more than two fractional digits to avoid implicit rounding.

```sql
SELECT total_egp FROM budget_monthly_totals WHERE user_id=1 AND year_month_key=202802;
SELECT category_id,total_egp FROM budget_monthly_categories WHERE user_id=1 AND year_month_key=202802;
SELECT category_id,SUM(amount) AS total_egp FROM budget_items
WHERE user_id=1 AND expense_date>='2028-02-01' AND expense_date<'2028-03-01'
GROUP BY category_id;
```

## Test ledger

Use the guarded runner and offline environment in README.md. Synthetic data only. The phase5 mode stops before V013. The check mode replays all fourteen migrations and confirms unchanged migration timestamps. Phase 6 commits synthetic rows to test InnoDB FULLTEXT after commit. It uses savepoints to test publication, visibility and budget rollback. Never execute this test stream against existing application data.

```bash
bash scripts/offline.sh apply phase5 lock-zero lock-null checksum
bash scripts/offline.sh check check
```

MySQL Community 8.4.13 offline initialization passed schema-only installation, separate Phase 5 regression, the 0 and NULL simulated lock failures and checksum rejection. Both fresh cumulative runs passed 223 expected rejections each (184 prior + 39 new). Positive checks include Arabic text and emoji, hidden/draft/rented/expired exclusion, disabled accounts, two bounding candidates reduced to one within 500 metres, matching preference roles, paused and private profiles, a leap-day expense and sums by owner, month, year and category. February 2028 totals were EGP 21.85 for account 1 and EGP 900.30 for account 2. The first account’s food category summed exactly to EGP 0.30. These tests do not establish connected concurrency, access control, index selection, 10,000-row latency or mobile integration.

| Case | Expected error | Rejected SQL |
|---|---:|---|
| 1 | 1452 | `UPDATE housing_listings SET neighborhood_id=2 WHERE listing_id=1` |
| 2 | 1452 | `UPDATE housing_listings SET owner_id=99 WHERE listing_id=1` |
| 3 | 3819 | `UPDATE housing_listings SET rent_price=0 WHERE listing_id=1` |
| 4 | 3819 | `UPDATE housing_listings SET rent_price=-1 WHERE listing_id=1` |
| 5 | 3819 | `UPDATE housing_listings SET area_sqm=0 WHERE listing_id=1` |
| 6 | 1265 | `UPDATE housing_listings SET furnishing='bad' WHERE listing_id=1` |
| 7 | 1265 | `UPDATE housing_listings SET property_type='bad' WHERE listing_id=1` |
| 8 | 1265 | `UPDATE housing_listings SET status='bad' WHERE listing_id=1` |
| 9 | 3819 | `UPDATE housing_listings SET available_until='2010-01-01' WHERE listing_id=1` |
| 10 | 3819 | `UPDATE housing_listings SET title_ar='  ' WHERE listing_id=1` |
| 11 | 3617 | `UPDATE housing_listings SET location=ST_GeomFromText('POINT(31 91)',4326,'axis-order=long-lat') WHERE listing_id=1` |
| 12 | 3616 | `UPDATE housing_listings SET location=ST_GeomFromText('POINT(181 30)',4326,'axis-order=long-lat') WHERE listing_id=1` |
| 13 | 1062 | `INSERT INTO saved_housing_listings(user_id,listing_id) VALUES(2,1)` |
| 14 | 1452 | `INSERT INTO saved_housing_listings(user_id,listing_id) VALUES(2,99)` |
| 15 | 1452 | `INSERT INTO saved_housing_listings(user_id,listing_id) VALUES(99,1)` |
| 16 | 1452 | `INSERT INTO housing_media(listing_id,image_url) VALUES(99,'sample')` |
| 17 | 1062 | `INSERT INTO housing_media(listing_id,image_url) VALUES(1,'sample')` |
| 18 | 1062 | `UPDATE roommate_profiles SET user_id=1 WHERE profile_id=2` |
| 19 | 1452 | `UPDATE roommate_profiles SET neighborhood_id=2 WHERE profile_id=1` |
| 20 | 1452 | `UPDATE roommate_profiles SET user_id=99 WHERE profile_id=1` |
| 21 | 3819 | `UPDATE roommate_profiles SET quiet_level=0 WHERE profile_id=1` |
| 22 | 3819 | `UPDATE roommate_profiles SET quiet_level=6 WHERE profile_id=1` |
| 23 | 3819 | `UPDATE roommate_profiles SET preferred_quiet_min=5,preferred_quiet_max=2 WHERE profile_id=1` |
| 24 | 3819 | `UPDATE roommate_profiles SET budget_min=-1 WHERE profile_id=1` |
| 25 | 3819 | `UPDATE roommate_profiles SET budget_max=0 WHERE profile_id=1` |
| 26 | 3819 | `UPDATE roommate_profiles SET budget_min=5000 WHERE profile_id=1` |
| 27 | 1265 | `UPDATE roommate_profiles SET visibility='unknown' WHERE profile_id=1` |
| 28 | 1292 | `UPDATE roommate_profiles SET move_in_date='2027-02-29' WHERE profile_id=1` |
| 29 | 1452 | `INSERT INTO roommate_profile_tags VALUES(99,1,'self')` |
| 30 | 1452 | `INSERT INTO roommate_profile_tags VALUES(1,99,'self')` |
| 31 | 1062 | `INSERT INTO roommate_profile_tags VALUES(1,1,'preferred')` |
| 32 | 1265 | `INSERT INTO roommate_profile_tags VALUES(1,1,'other')` |
| 33 | 3819 | `UPDATE budget_items SET amount=0 WHERE expense_id=1` |
| 34 | 3819 | `UPDATE budget_items SET amount=-0.01 WHERE expense_id=1` |
| 35 | 1452 | `UPDATE budget_items SET user_id=99 WHERE expense_id=1` |
| 36 | 1452 | `UPDATE budget_items SET category_id=99 WHERE expense_id=1` |
| 37 | 1292 | `UPDATE budget_items SET expense_date='2026-02-29' WHERE expense_id=1` |
| 38 | 1292 | `UPDATE budget_items SET expense_date='0000-00-00' WHERE expense_id=1` |
| 39 | 1048 | `UPDATE budget_items SET expense_date=NULL WHERE expense_id=1` |

## Physical dictionary and indexes

The extracts show fields, types, keys, checks and view projections. Executable migrations add InnoDB, utf8mb4 and utf8mb4_unicode_ci to every table. Use emit.sh for deployment into a disposable test schema.

```sql
CREATE TABLE housing_listings (
  listing_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_id BIGINT UNSIGNED NOT NULL,
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED NOT NULL,
  title_ar VARCHAR(180) NOT NULL,
  description_ar TEXT NOT NULL,
  search_ar MEDIUMTEXT GENERATED ALWAYS AS (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CONCAT(title_ar,' ',description_ar),'أ','ا'),'إ','ا'),'آ','ا'),'ـ',''),'ً',''),'ٌ',''),'ٍ',''),'َ',''),'ُ',''),'ِ',''),'ّ',''),'ْ','')) STORED,
  rent_price DECIMAL(10,2) NOT NULL,
  furnishing ENUM('unfurnished','partial','furnished') NOT NULL,
  property_type ENUM('apartment','studio','room','shared_room','house') NOT NULL,
  area_sqm DECIMAL(8,2),
  bedrooms SMALLINT UNSIGNED,
  address_ar VARCHAR(320) NOT NULL,
  location POINT NOT NULL SRID 4326,
  available_from DATE NOT NULL,
  available_until DATE,
  status ENUM('draft','published','hidden','rented','archived') NOT NULL DEFAULT 'draft',
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  FOREIGN KEY(owner_id) REFERENCES users(user_id),
  FOREIGN KEY(governorate_id,neighborhood_id) REFERENCES neighborhoods(governorate_id,neighborhood_id),
  INDEX owner_listings(owner_id,status,updated_at),
  INDEX housing_filter(governorate_id,neighborhood_id,status,furnishing,rent_price,listing_id),
  INDEX housing_date(governorate_id,neighborhood_id,status,available_from,listing_id),
  FULLTEXT INDEX housing_words(search_ar),
  SPATIAL INDEX housing_geo(location),
  CHECK (rent_price>0 AND (area_sqm IS NULL OR area_sqm>0)),
  CHECK (available_until IS NULL OR available_until>=available_from),
  CHECK (REGEXP_LIKE(title_ar,'[^[:space:]]') AND REGEXP_LIKE(description_ar,'[^[:space:]]') AND REGEXP_LIKE(address_ar,'[^[:space:]]'))
);
CREATE TABLE housing_media (
  media_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  listing_id BIGINT UNSIGNED NOT NULL,
  image_url VARCHAR(1024) NOT NULL,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE(listing_id,sort_order),
  FOREIGN KEY(listing_id) REFERENCES housing_listings(listing_id),
  CHECK (REGEXP_LIKE(image_url,'[^[:space:]]'))
);
CREATE TABLE saved_housing_listings (
  user_id BIGINT UNSIGNED NOT NULL,
  listing_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY(user_id,listing_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(listing_id) REFERENCES housing_listings(listing_id)
);
CREATE SQL SECURITY INVOKER VIEW public_housing AS
SELECT h.listing_id,h.governorate_id,h.neighborhood_id,h.title_ar,h.rent_price,h.furnishing,
 h.property_type,h.area_sqm,h.bedrooms,h.available_from,h.available_until
FROM housing_listings h JOIN users u ON u.user_id=h.owner_id
WHERE h.status='published' AND u.status='active' AND (h.available_until IS NULL OR h.available_until>=UTC_DATE());
CREATE TABLE roommate_profiles (
  profile_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL UNIQUE,
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED NOT NULL,
  budget_min DECIMAL(10,2) NOT NULL DEFAULT 0,
  budget_max DECIMAL(10,2) NOT NULL,
  habits TEXT,
  bio_ar TEXT,
  quiet_level TINYINT UNSIGNED NOT NULL,
  preferred_quiet_min TINYINT UNSIGNED NOT NULL DEFAULT 1,
  preferred_quiet_max TINYINT UNSIGNED NOT NULL DEFAULT 5,
  move_in_date DATE NOT NULL,
  visibility ENUM('private','visible','paused') NOT NULL DEFAULT 'private',
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  INDEX roommate_filter(governorate_id,neighborhood_id,visibility,budget_max,quiet_level),
  INDEX roommate_move(governorate_id,neighborhood_id,visibility,move_in_date),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(governorate_id,neighborhood_id) REFERENCES neighborhoods(governorate_id,neighborhood_id),
  CHECK (budget_min>=0 AND budget_max>0 AND budget_max>=budget_min),
  CHECK (quiet_level BETWEEN 1 AND 5 AND preferred_quiet_min BETWEEN 1 AND 5 AND preferred_quiet_max BETWEEN preferred_quiet_min AND 5)
);
CREATE TABLE lifestyle_tags (
  tag_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slug VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
  name_ar VARCHAR(100) NOT NULL UNIQUE,
  CHECK (REGEXP_LIKE(slug,'^[a-z0-9]+(-[a-z0-9]+)*$') AND REGEXP_LIKE(name_ar,'[^[:space:]]'))
);
CREATE TABLE roommate_profile_tags (
  profile_id BIGINT UNSIGNED NOT NULL,
  tag_id BIGINT UNSIGNED NOT NULL,
  tag_role ENUM('self','preferred') NOT NULL,
  PRIMARY KEY(profile_id,tag_id,tag_role),
  INDEX trait_profiles(tag_id,tag_role,profile_id),
  FOREIGN KEY(profile_id) REFERENCES roommate_profiles(profile_id),
  FOREIGN KEY(tag_id) REFERENCES lifestyle_tags(tag_id)
);
CREATE SQL SECURITY INVOKER VIEW visible_roommates AS
SELECT r.profile_id,r.governorate_id,r.neighborhood_id,r.budget_min,r.budget_max,r.quiet_level,r.move_in_date
FROM roommate_profiles r JOIN users u ON u.user_id=r.user_id
WHERE r.visibility='visible' AND u.status='active';
CREATE TABLE budget_categories (
  category_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slug VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
  name_ar VARCHAR(100) NOT NULL UNIQUE,
  icon_key VARCHAR(80) NOT NULL,
  CHECK (REGEXP_LIKE(slug,'^[a-z0-9]+(-[a-z0-9]+)*$') AND REGEXP_LIKE(name_ar,'[^[:space:]]'))
);
CREATE TABLE budget_items (
  expense_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  category_id BIGINT UNSIGNED NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  expense_date DATE NOT NULL,
  notes_ar VARCHAR(500),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  INDEX budget_month(user_id,expense_date,category_id),
  INDEX budget_category(user_id,category_id,expense_date),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(category_id) REFERENCES budget_categories(category_id),
  CHECK (amount>0)
);
CREATE SQL SECURITY INVOKER VIEW budget_monthly_totals AS
SELECT user_id,EXTRACT(YEAR_MONTH FROM expense_date) AS year_month_key,SUM(amount) AS total_egp
FROM budget_items GROUP BY user_id,EXTRACT(YEAR_MONTH FROM expense_date);
CREATE SQL SECURITY INVOKER VIEW budget_monthly_categories AS
SELECT user_id,EXTRACT(YEAR_MONTH FROM expense_date) AS year_month_key,category_id,SUM(amount) AS total_egp
FROM budget_items GROUP BY user_id,EXTRACT(YEAR_MONTH FROM expense_date),category_id;
```
