## V020 · Private community bookmarks

The API now requires V020. Apply all migrations in order using the command below. V020 adds [community_bookmarks](migrations/V020.sql) with one row per user and post. An index supports the most recent saves per user. V001–V019 retain their original checksums. The ERD predates V020. See the [physical dictionary](docs/DICTIONARY.md) for the new table.

## Folder layout

- **migrations/** — V001–V020, in application order; original SQL bytes and checksums are preserved.
- **tests/** — synthetic SQL tests, benchmark, catalog and concurrency probes.
- **scripts/** — isolated offline and catalog capture helpers.
- **docs/** — physical data dictionary and historical phase reports.
- **erd/** — editable Draw.io ERD (open [Ghorba.drawio](erd/Ghorba.drawio)).
- **evidence/** — historical SQL verification evidence; not application data.
- **emit.sh** — stable migration/test entry point; run bash database/emit.sh apply from the project root.

All shell commands in the phase notes use the database directory as their working directory. The original phase counts are historical; this folder layout does not change SQL behavior.


## V019 · Egyptian governorates

Run `bash database/emit.sh apply` from the repository root, piping to one authorized MySQL 8 connection as described in [backend setup](../backend/README.md). Both the normal runner and the disposable demo apply through V020. Restart the demo for a new disposable database. V019 adds data only. It inserts missing Arabic names in one transaction, preserving existing IDs, points, activation flags and foreign keys. A fresh database has 27 active rows. The API sorts governorates by name. Existing custom rows and spelling variants are never deleted or renamed. The API returns active names sorted by name. Use returned IDs, not list positions.

The [Egyptian State Information Service](https://sis.gov.eg/en/egypt/basic-information) reports 27 governorates and [enumerates them in the election timetable](https://sis.gov.eg/en/media-center/news/egypt-announces-timetable-of-2025-parliamentary-elections/). Coordinates come from [GeoNames Egypt](https://download.geonames.org/export/dump/EG.zip), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The migration records the GeoNames ID and city name for each PPLC/PPLA record. Coordinates are approximate administrative-capital anchors for initial map positioning, not polygon centroids, addresses or verified neighborhoods. WKT uses longitude then latitude with explicit axis order and SRID 4326. No businesses or districts are seeded by this migration. Empty districts and listings are expected outside existing fixtures.

Previous extension: [V018 review reporting and ERD](docs/V018.md). The original implementation log below covers V001–V017. The cumulative check now also applies and replays V018, V019 and V020.

# Ghorba | Database implementation log • Phases 0–7

**Local branch** `db/identity` from `26e5c1a1197bf3e665c739a3b8df0a7a2b67c847` in mostafa245987/Ghorba. No existing SQL files or pubspec.yaml found at fetched remote branch tips. The base has root main.dart, mock storage and placeholder app folders. No Flutter changes. Database-only scope. This log is an input for the final database PDF after all slices.

**Start here.** This cumulative package replaces the original invocation instructions. The authoritative current files are [Phase 7 acceptance](docs/PHASE7.md), the [physical dictionary](docs/DICTIONARY.md), and erd/Ghorba.drawio. Earlier page counts and schemas are historical snapshots. Read [Phase 6](docs/PHASE6.md), [Phase 5](docs/PHASE5.md), [Phase 4](docs/PHASE4.md), [Phase 3](docs/PHASE3.md) and [Phase 2](docs/PHASE2.md) for the new dictionary, design decisions and test ledger. Open erd/Ghorba.drawio for the complete editable ERD. The original four migrations and tests/tests.sql retain their bytes from e00d6ed19c949715195315c8bef158cf9e556d24. No migration history edits or rebuilds are needed for a clean Phase 01 schema.

## Phase 0–1

| Order | Tables | Design |
|---|---|---|
| V001 | schema_migrations | One version and file SHA-256 per migration. NULL applied_at flags incomplete work. |
| V002 | governorates, neighborhoods | Arabic names, SRID 4326 centers and locality pairs. Names unique per governorate. |
| V003 | users, user_addresses | Optional neighborhood on a user, required neighborhood on an address. A user may have zero or one default. The owner/address unique pair is ready for future references. |
| V003 | otp_verifications | Registration can precede a user. Login and phone change require one. At most one unclosed challenge per phone and purpose. Explicitly close expired records before reissue. |
| V003 | auth_sessions, session_refresh_tokens | One open refresh row per session. Consume before replacement. Revoke at session level. |
| V004 | idempotency_requests | Keys scoped to actor and operation. Store a resource reference, never a full credential response. |
| V004 | outbox_events, outbox_delivery_attempts | Unique event keys, leased work and unique attempt numbers. Aggregate identifiers are generic event metadata. Delivery attempts reference a real event. |

All tables use InnoDB and utf8mb4_unicode_ci by default. Identifiers and digests use binary or ASCII fields. Server-generated times assume UTC sessions. Use explicit longitude then latitude with axis-order=long-lat. Restrictive FK deletes preserve dependent rows. Strict SQL mode is required on every writing connection. Phone strings follow the Egyptian mobile pattern. Emergency contact numbers are outside this slice.

### ERD

```mermaid
erDiagram
  SCHEMA_MIGRATIONS {
    smallint version_no PK
    binary body_sha256
    datetime applied_at
  }
  GOVERNORATES ||--o{ NEIGHBORHOODS : contains
  GOVERNORATES ||--o{ USERS : selected
  NEIGHBORHOODS o|--o{ USERS : home
  USERS ||--o{ USER_ADDRESSES : owns
  NEIGHBORHOODS ||--o{ USER_ADDRESSES : locates
  USERS o|--o{ OTP_VERIFICATIONS : binds
  USERS ||--o{ AUTH_SESSIONS : owns
  AUTH_SESSIONS ||--o{ SESSION_REFRESH_TOKENS : rotates
  USERS ||--o{ IDEMPOTENCY_REQUESTS : scopes
  OUTBOX_EVENTS ||--o{ OUTBOX_DELIVERY_ATTEMPTS : records
```

### Required runner for every version

Use Bash, sha256sum, awk and a fresh fail-fast MySQL 8.4 batch connection. Never source migration files directly, enable --force, use an interactive client, reconnect mid-stream or concatenate them manually. Run from database/. Preserve LF endings.

```bash
set -euo pipefail
# For a dedicated disposable empty ghorba_test_a only, using private connection settings
bash emit.sh check | mysql --defaults-file="$TEST_CNF" --skip-reconnect --default-character-set=utf8mb4 ghorba_test_a
# For schema alone (new or clean previous test schema), without fixtures
bash emit.sh apply | mysql --defaults-file="$TEST_CNF" --skip-reconnect --default-character-set=utf8mb4 ghorba_test_a
```

The connected commands are illustrative. Only the offline path was verified. Use a dedicated migration account with schema DDL, routine creation/removal, EXECUTE, and DML privileges. Each file takes a per-schema advisory lock. emit.sh supplies its original SHA-256 and injects a fail-fast statement immediately after GET_LOCK, before DELIMITER and CREATE PROCEDURE. Only a null-safe match to 1 proceeds. For 0 or NULL a deliberately multirow scalar subquery raises 1242. The batch must stop on that error. The original helper guard remains defense in depth. The runner is part of the migration protocol. Raw legacy SQL retains the original race when used alone.

Each successful step drops its helper and releases its lock. Replays skip application DDL by checking version and digest. DDL commits implicitly. After interruption inspect orphan routines, applied_at and actual objects before controlled repair. A mismatch stops the run. Never edit recorded checksums to force success. Rebuild disposable schemas from scratch if needed. A file checksum cannot detect manual schema edits.

### Offline reproduction

Use a non-root account and a private directory. L must be absolute, with MySQL 8.4 installed under $L/local/usr and dependencies on its library path. These are disposable --initialize-insecure directories without network listeners. Never start them as servers.

```bash
export L=/absolute/path/to/mysql-lab
export LD_LIBRARY_PATH="$L/local/usr/lib/x86_64-linux-gnu"
mkdir -p -m 700 "$L/run"
bash scripts/offline.sh lock-zero lock-null foundation foundation checksum
bash scripts/offline.sh phase2 phase3 phase4 phase5 phase6 check check
```

Each mode uses a new directory. Lock modes substitute the indicated GET_LOCK result and expect error 1242 before helper creation. The checksum control supplies an incorrect V002 digest after an initial installation and expects error 1644. Failed initialization directories from these controls are intentionally unusable. Successful modes check an extra test-only verified_slice sentinel. The phase2 mode installs V001–V004 twice, runs the original tests, upgrades through V007, reruns all seven and executes the Phase 2 fixtures. The phase3 mode continues through V008, replays all eight migrations and runs tests/tests-phase3.sql. The phase4 mode then installs V009 and V010, replays V001–V010, and runs tests/tests-phase4.sql with a session-only clock change. The phase5 mode continues through V011 booking guard tests, V012 financial tests and a full V001–V012 replay. The phase6 mode adds V013 and V014, replays all fourteen versions and runs tests/tests-phase6.sql. The check mode then adds V015–V017, replays all seventeen migrations and runs tests/tests-phase7.sql. Phases 2, 3 and 6 commit synthetic data to exercise full-text indexes. Never point these tests at existing data.

### Evidence and limits

MySQL Community 8.4.13 (8.4.13.1 Debian build), two clean data directories. Both installed four versions and reran them with unchanged timestamps. Both reached the final sentinel. Separate altered-digest run rejected V002 with SQL error 1644. No connected server tests because socket creation returned Operation not permitted.

Each run executed **23 expected SQL rejections** with exact MySQL error handlers. Cases 1–5 cover duplicate or invalid phones, invalid role, verification and locality. Cases 6–8 cover address locality, duplicate default and restrictive deletion. Cases 9–14 cover OTP attempts, digest length, expiry, completion and duplicate open challenges. Cases 15–17 cover session and refresh expiry and duplicate open tokens. Cases 18–19 cover idempotency scope and outcome. Cases 20–23 cover missing lease or completion times, repeated attempts and orphan attempts. Unexpected errors abort. Additional successful paths include Arabic OTP-only registration data, two actors sharing a request key, replacement OTP and refresh rows, and fixture rollback. Synthetic phone-shaped values are placeholders only. Coordinates are illustrative, digest fields use dummy repeated bytes. No messages are sent. Tests roll back data but auto-increment sequences can advance.

SQL enforces row shape and uniqueness. Future backend work must authorize roles and owners, match login phones to accounts, enforce resend and live expiry rules, generate secure digests, atomically consume challenges, revoke replayed sessions, validate payloads and prevent secret leakage, process events and restrict attempt updates. No security, concurrent client, API, Flutter or performance certification is implied.

## Phase 0–1 physical dictionary and explicit indexes

Column definitions below transcribe the migration bodies. PK means primary key. Unspecified nullability is optional except primary keys. MySQL also creates supporting FK indexes when needed.

#### `schema_migrations`

```sql
version_no SMALLINT UNSIGNED PRIMARY KEY,
  body_sha256 BINARY(32) NOT NULL,
  started_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  applied_at DATETIME(6) NULL,
  CHECK (version_no > 0)
```

#### `governorates`

```sql
governorate_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name_ar VARCHAR(100) NOT NULL UNIQUE,
  center POINT NOT NULL SRID 4326,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  CHECK (CHAR_LENGTH(TRIM(name_ar)) > 0 AND is_active IN (0,1))
```

#### `neighborhoods`

```sql
neighborhood_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  governorate_id BIGINT UNSIGNED NOT NULL,
  name_ar VARCHAR(120) NOT NULL,
  center POINT NOT NULL SRID 4326,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  UNIQUE (governorate_id, neighborhood_id),
  UNIQUE (governorate_id, name_ar),
  FOREIGN KEY (governorate_id) REFERENCES governorates(governorate_id),
  CHECK (CHAR_LENGTH(TRIM(name_ar)) > 0 AND is_active IN (0,1))
```

#### `users`

```sql
user_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(160) NOT NULL,
  phone_number VARCHAR(13) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
  email VARCHAR(254) NULL UNIQUE,
  password_hash VARBINARY(255) NULL,
  role ENUM('user','provider','admin') NOT NULL DEFAULT 'user',
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED NULL,
  avatar_url VARCHAR(1024) NULL,
  is_phone_verified BOOLEAN NOT NULL DEFAULT FALSE,
  status ENUM('pending','active','suspended','disabled') NOT NULL DEFAULT 'pending',
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  FOREIGN KEY (governorate_id) REFERENCES governorates(governorate_id),
  FOREIGN KEY (governorate_id, neighborhood_id) REFERENCES neighborhoods(governorate_id, neighborhood_id),
  CHECK (CHAR_LENGTH(TRIM(full_name)) > 0),
  CHECK (REGEXP_LIKE(phone_number, '^[+]201[0125][0-9]{8}$') AND CHAR_LENGTH(phone_number)=13),
  CHECK (is_phone_verified IN (0,1) AND (status <> 'active' OR is_phone_verified=1)),
  CHECK (password_hash IS NULL OR OCTET_LENGTH(password_hash)>=32)
```

#### `user_addresses`

```sql
address_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED NOT NULL,
  label VARCHAR(100) NOT NULL,
  street_details VARCHAR(300) NOT NULL,
  building VARCHAR(30), floor_no VARCHAR(30), apartment VARCHAR(30),
  landmark_notes VARCHAR(255),
  location POINT SRID 4326,
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  default_owner BIGINT UNSIGNED GENERATED ALWAYS AS (IF(is_default=1,user_id,NULL)) STORED,
  UNIQUE(default_owner),
  UNIQUE(user_id,address_id),
  FOREIGN KEY (user_id) REFERENCES users(user_id),
  FOREIGN KEY (governorate_id, neighborhood_id) REFERENCES neighborhoods(governorate_id, neighborhood_id),
  CHECK (is_default IN (0,1) AND CHAR_LENGTH(TRIM(street_details))>0 AND CHAR_LENGTH(TRIM(label))>0)
```

#### `otp_verifications`

```sql
challenge_id BINARY(16) PRIMARY KEY,
  user_id BIGINT UNSIGNED NULL,
  phone_number VARCHAR(13) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  purpose ENUM('register','login','phone_change') NOT NULL,
  code_hash VARBINARY(32) NOT NULL,
  key_version SMALLINT UNSIGNED NOT NULL,
  attempts TINYINT UNSIGNED NOT NULL DEFAULT 0,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  expires_at DATETIME(6) NOT NULL,
  verified_at DATETIME(6), invalidated_at DATETIME(6),
  open_guard TINYINT GENERATED ALWAYS AS (IF(verified_at IS NULL AND invalidated_at IS NULL,1,NULL)) STORED,
  UNIQUE(phone_number,purpose,open_guard),
  INDEX(phone_number,created_at),
  INDEX(expires_at),
  FOREIGN KEY (user_id) REFERENCES users(user_id),
  CHECK (REGEXP_LIKE(phone_number, '^[+]201[0125][0-9]{8}$') AND CHAR_LENGTH(phone_number)=13),
  CHECK ((purpose='register' AND user_id IS NULL) OR (purpose<>'register' AND user_id IS NOT NULL)),
  CHECK (attempts<=5 AND key_version>0 AND OCTET_LENGTH(code_hash)=32),
  CHECK (expires_at>created_at AND expires_at<=created_at+INTERVAL 5 MINUTE),
  CHECK (verified_at IS NULL OR (invalidated_at IS NULL AND verified_at>=created_at AND verified_at<expires_at AND attempts<5)),
  CHECK (invalidated_at IS NULL OR invalidated_at>=created_at)
```

#### `auth_sessions`

```sql
session_id BINARY(16) PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  access_token_hash VARBINARY(32) NOT NULL UNIQUE,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  access_expires_at DATETIME(6) NOT NULL,
  expires_at DATETIME(6) NOT NULL,
  revoked_at DATETIME(6),
  INDEX(user_id,revoked_at,expires_at),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  CHECK (OCTET_LENGTH(access_token_hash)=32),
  CHECK (created_at<access_expires_at AND access_expires_at<=expires_at AND expires_at<=created_at+INTERVAL 30 DAY),
  CHECK (revoked_at IS NULL OR revoked_at>=created_at)
```

#### `session_refresh_tokens`

```sql
token_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  session_id BINARY(16) NOT NULL,
  token_hash VARBINARY(32) NOT NULL UNIQUE,
  issued_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  expires_at DATETIME(6) NOT NULL,
  consumed_at DATETIME(6),
  open_guard TINYINT GENERATED ALWAYS AS (IF(consumed_at IS NULL,1,NULL)) STORED,
  UNIQUE(session_id,open_guard),
  INDEX(expires_at),
  FOREIGN KEY(session_id) REFERENCES auth_sessions(session_id),
  CHECK (OCTET_LENGTH(token_hash)=32 AND issued_at<expires_at),
  CHECK (consumed_at IS NULL OR (consumed_at>=issued_at AND consumed_at<expires_at))
```

#### `idempotency_requests`

```sql
request_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  actor_user_id BIGINT UNSIGNED NOT NULL,
  operation VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  idempotency_key VARBINARY(128) NOT NULL,
  request_hash VARBINARY(32) NOT NULL,
  outcome ENUM('pending','succeeded','failed') NOT NULL DEFAULT 'pending',
  response_status SMALLINT UNSIGNED,
  response_reference VARCHAR(160),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE(actor_user_id,operation,idempotency_key),
  INDEX(outcome,created_at),
  FOREIGN KEY(actor_user_id) REFERENCES users(user_id),
  CHECK (OCTET_LENGTH(request_hash)=32 AND OCTET_LENGTH(idempotency_key)>0 AND CHAR_LENGTH(TRIM(operation))>0),
  CHECK ((outcome='pending' AND response_status IS NULL AND response_reference IS NULL) OR
    (response_status IS NOT NULL AND ((outcome='succeeded' AND response_status BETWEEN 200 AND 299) OR
    (outcome='failed' AND response_status BETWEEN 400 AND 599))))
```

#### `outbox_events`

```sql
event_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  event_key VARBINARY(128) NOT NULL UNIQUE,
  event_type VARCHAR(100) CHARACTER SET ascii NOT NULL,
  aggregate_type VARCHAR(80) CHARACTER SET ascii NOT NULL,
  aggregate_id VARBINARY(64) NOT NULL,
  payload JSON NOT NULL,
  status ENUM('pending','processing','delivered','dead') NOT NULL DEFAULT 'pending',
  attempt_count INT UNSIGNED NOT NULL DEFAULT 0,
  available_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  lease_expires_at DATETIME(6),
  processed_at DATETIME(6),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX(status,available_at,event_id),
  INDEX(status,lease_expires_at),
  CHECK (OCTET_LENGTH(event_key)>0 AND OCTET_LENGTH(aggregate_id)>0 AND JSON_TYPE(payload)='OBJECT'),
  CHECK ((status='processing')=(lease_expires_at IS NOT NULL)),
  CHECK ((status='delivered')=(processed_at IS NOT NULL)),
  CHECK (processed_at IS NULL OR processed_at>=created_at)
```

#### `outbox_delivery_attempts`

```sql
attempt_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  event_id BIGINT UNSIGNED NOT NULL,
  attempt_number INT UNSIGNED NOT NULL,
  result ENUM('success','retry','permanent_failure') NOT NULL,
  error_code VARCHAR(64) CHARACTER SET ascii,
  attempted_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE(event_id,attempt_number),
  FOREIGN KEY(event_id) REFERENCES outbox_events(event_id),
  CHECK (attempt_number>0 AND (result<>'success' OR error_code IS NULL))
```
