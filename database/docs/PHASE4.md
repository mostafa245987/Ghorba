# Ghorba • Phase 4 database log

> Historical phase notes. Run commands from the database directory; see [current folder layout](../README.md#folder-layout), [ERD](../erd/Ghorba.drawio), and [SQL tests](../tests/).

The database slice follows d340d4da3fa2a6aeb4dccf4146a9534c2bf77fca. V001–V008 and earlier tests remain unchanged. V009 and V010 add 8 tables, 15 FKs, 17 triggers and one invoker view. Cumulative schema totals are 36 base tables, 54 foreign keys, 17 triggers and 3 views. See pages 7 and 8 of Ghorba.drawio. Blue boxes abbreviate existing entities.

## Migration and recovery

Run from database/ as described in README.md. Never source raw migration files. The fail-fast runner inserts a guard after acquiring the advisory lock and before any helper DDL. V009 and V010 create tables in the version helper. MySQL trigger DDL follows outside the helper, under the same lock. The runner marks the version applied only after trigger creation. On replay CREATE TRIGGER IF NOT EXISTS may produce duplicate-name notes. It does not verify an existing trigger body. Use a clean schema and reserved gh_ trigger namespace. Treat partial DDL, missing recorded dependencies or conflicting trigger names as migration incidents. Inspect definitions and recover from a verified backup or rebuild a disposable schema. Never rewrite applied checksums. Connected installations need TRIGGER permission and may require server policy approval for binary logging. The optional clock test changes only the disposable connection’s session timestamp.

## Slots and reservations

- V009 **provider_slots** stores immutable UTC half-open intervals. Touching intervals are allowed. Closed windows remain part of the calendar and cannot be overlaid. Change only status to stop new holds. The insert trigger locks the provider row before a locking overlap read. Multiple providers can share a time window. Use consistent provider order, retry complete deadlocked transactions and avoid in-place calendar edits.
- V010 **service_bookings** uses an immutable slot reference for scheduled start and end, which avoids duplicated local date and label fields. Future clients convert to Africa/Cairo. Emergency orders require neither slot nor seat. A specific offering is required in this slice. The provider account must differ from the customer. The decimal inspection fee is EGP. Cash and InstaPay are intention labels only.
- **slot_reservations** records one reservation per scheduled booking. Choose an integer seat from 1 through capacity. Capacity is FK-bound to the slot and the supplied seat and provider are FK-bound to the booking. The insert trigger locks the open slot, rejects past starts and creates the hold. A unique live seat per slot enforces capacity without count-then-insert. Different seats can be used in parallel subject to slot locking. Conflicts roll back the whole insert. Use a different available seat on a fresh transaction after a genuine seat collision. Retain the same logical request key.
- Holds expire at the earlier of the start time and 15 minutes. Expired holds cannot be confirmed. They still occupy capacity until a future worker or authorized participant explicitly cancels the pending booking. The trigger marks the reservation expired and frees the seat. Confirmed bookings release their seat on permitted cancellation. Completed jobs consume seats permanently for that window. **provider_slot_counts** counts non-null live seats including held, confirmed and consumed seats. Closed slots cannot accept new bookings.
- Unique (user_id,idempotency_key) reserves each customer’s booking key permanently. Keys are binary and the request digest is 32 bytes. Future code must supply a canonical digest, distinguish key conflicts from seat or code conflicts, compare the digest and return the original result on a matching retry. SQL alone does not perform response replay or verify the supplied price, snapshots, eligibility, geography, active provider or emergency availability.

## Status, identity and privacy

```mermaid
stateDiagram-v2
    [*] --> pending
    pending --> confirmed
    pending --> cancelled
    confirmed --> cancelled
    confirmed --> en_route
    en_route --> cancelled
    en_route --> inspecting
    inspecting --> in_progress
    inspecting --> completed
    in_progress --> completed
    completed --> [*]
    cancelled --> [*]
```

- Bookings begin pending at version 1 by the customer. The customer/address, provider/technician, provider/offering and provider/slot pairs are physical FKs. Creation and state changes append **booking_status_history** including version, participant, note and time. The history CHECK rejects illegal edges in the same transaction. Repeated and terminal updates are blocked, as are history edits and deletes. Set the correct changed_by_user_id and note_ar on each transition. Use a version predicate for stale client writes. Direct user authentication and actor-specific permissions remain future work. Participant IDs alone cannot establish the database caller’s identity.
- Address and service snapshots are nonempty JSON objects. The issue tags must be an array. The booking trigger prevents changing the snapshots, fee, identity, idempotency fields and other booking terms. **booking_photos** stores a media locator. Future storage controls must authorize access and enforce retention.
- **booking_pins** holds an arrival digest only, bound to an immutable booking and its customer/technician pair. The slot for one open challenge is freed by consumption or invalidation. Reissue requires closing any prior open record. The database limits lifetime to 15 minutes, caps attempts at five and protects closed records. An unexpired consumed record is required for inspection. SQL does not compare a PIN or prove atomic caller behavior. A future service must lock the booking first, check the assigned technician and challenge, verify a server-keyed digest, mark it consumed with a conditional write and transition to inspection in one transaction. Persist failed attempts separately from a rolled-back success path. Never log PINs. The test digests are repeated bytes with no real secret.
- **booking_tracking** contains one latest SRID 4326 point and ETA. It can be written only en route. Inspection and cancellation clear it. The trigger owns updated_at. Future reads must authorize the two participants, reject stale updates and limit backup/log retention. The test uses synthetic longitude 31.25 and latitude 30.05.
- **booking_messages** binds its participant tuple to the booking and permits only those sender IDs. The read flag is constrained to 0 or 1. Future controls must enforce sender identity, read access and editing restrictions. Grant no direct application writes on reservation or history rows.
- No external actions, identity verification, billing, schedules outside the database or app code were added.

## Verification

MySQL Community 8.4.13 offline initialization in disposable private directories. Schema-only apply, prior 77-case Phase 3 suite, simulated lock failures (0 and NULL, error 1242) and altered checksum (1644) passed. The final cumulative suite passed twice in clean directories. Each run reapplies all ten versions and checks unchanged migration timestamps. The 45 new expected rejections bring the cumulative total to 122 per run. Successful checks cover Arabic messaging by both participants, adjacent windows, other providers sharing time, emergency booking without a reservation, cross-customer key scope, repeated booking after savepoint rollback, seat reuse after cancellation, two distinct seats, a full six-version job, protected snapshots after address edits, PIN reissue, inspection rollback restoring tracking and PIN, terminal cleanup and full fixture rollback. The last test advances the session clock 16 minutes and checks expiration and release. Earlier directory and community fixtures remain in the disposable schema.

```bash
bash scripts/offline.sh apply lock-zero lock-null checksum phase3
bash scripts/offline.sh check check
```

No connected concurrency or deadlock tests ran. The environment previously refused MySQL socket creation. Unique and locking controls were exercised sequentially. No live authorization, PIN delivery, retrieval privacy or performance benchmarks are certified.

| Case | MySQL error | Rejected operation |
|---|---:|---|
| 1 | 3819 | `INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity) VALUES(1,@end,@end,1)` |
| 2 | 3819 | `INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity) VALUES(1,@end+INTERVAL 2 HOUR,@end+INTERVAL 3 HOUR,0)` |
| 3 | 1644 | `INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity) VALUES(1,@start+INTERVAL 5 MINUTE,@end+INTERVAL 1 HOUR,1)` |
| 4 | 1644 | `UPDATE provider_slots SET capacity=3 WHERE slot_id=11` |
| 5 | 1452 | Another customer’s address |
| 6 | 1452 | Other provider slot |
| 7 | 1452 | Other provider offering |
| 8 | 1452 | Wrong technician |
| 9 | 1062 | Duplicate customer key |
| 10 | 1062 | Occupied seat |
| 11 | 3819 | Seat over capacity |
| 12 | 3819 | Emergency with scheduled slot |
| 13 | 1644 | Closed window |
| 14 | 1644 | New booking already completed |
| 15 | 1265 | `UPDATE service_bookings SET status='bogus' WHERE booking_id=1` |
| 16 | 3819 | `UPDATE service_bookings SET status='completed' WHERE booking_id=1` |
| 17 | 1644 | `UPDATE service_bookings SET address_snapshot=JSON_OBJECT('x',1),status='confirmed' WHERE booking_id=1` |
| 18 | 1644 | `UPDATE service_bookings SET inspection_fee_snapshot=1,status='confirmed' WHERE booking_id=1` |
| 19 | 1644 | `UPDATE slot_reservations SET status='released',released_at=NOW(6) WHERE booking_id=1` |
| 20 | 1644 | `INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 1 MINUTE)` |
| 21 | 1644 | `INSERT INTO booking_tracking VALUES(1,@p,7,NOW(6))` |
| 22 | 3819 | `INSERT INTO booking_messages(booking_id,customer_id,technician_id,sender_user_id,body_text) VALUES(1,1,2,3,'تجربة')` |
| 23 | 1452 | `INSERT INTO booking_messages(booking_id,customer_id,technician_id,sender_user_id,body_text) VALUES(1,3,2,3,'تجربة')` |
| 24 | 1452 | `INSERT INTO booking_photos(booking_id,image_url) VALUES(99,'test')` |
| 25 | 1644 | `DELETE FROM booking_status_history WHERE booking_id=1` |
| 26 | 1644 | `UPDATE booking_status_history SET note_ar='تغيير' WHERE booking_id=1` |
| 27 | 1644 | `INSERT INTO booking_status_history(booking_id,version,from_status,to_status,changed_by_user_id) VALUES(1,2,'pending','confirmed',2)` |
| 28 | 3819 | `UPDATE service_bookings SET status='confirmed',changed_by_user_id=3 WHERE booking_id=1` |
| 29 | 1644 | `UPDATE service_bookings SET status='inspecting' WHERE booking_id=1` |
| 30 | 3819 | `INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)-INTERVAL 1 SECOND)` |
| 31 | 3819 | `INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 16 MINUTE)` |
| 32 | 3819 | `INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,'bad',1,NOW(6)+INTERVAL 1 MINUTE)` |
| 33 | 1062 | `INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 10 MINUTE)` |
| 34 | 3819 | `UPDATE booking_pins SET attempts=6 WHERE booking_id=1` |
| 35 | 1644 | `UPDATE booking_pins SET consumed_at=expires_at WHERE booking_id=1` |
| 36 | 3617 | `UPDATE booking_tracking SET technician_location=ST_GeomFromText('POINT(31 93)',4326,'axis-order=long-lat') WHERE booking_id=1` |
| 37 | 3819 | `UPDATE booking_pins SET consumed_at=NOW(6) WHERE open_guard=1` |
| 38 | 1644 | `UPDATE booking_pins SET attempts=0 WHERE open_guard=1` |
| 39 | 1644 | `UPDATE booking_pins SET consumed_at=NULL WHERE consumed_at IS NOT NULL` |
| 40 | 1644 | `UPDATE service_bookings SET status='confirmed' WHERE booking_id=1` |
| 41 | 1644 | `UPDATE service_bookings SET status='pending' WHERE booking_id=3` |
| 42 | 1644 | `DELETE FROM slot_reservations WHERE booking_id=3` |
| 43 | 1644 | `DELETE FROM service_bookings WHERE booking_id=1` |
| 44 | 1644 | Consume a challenge after the clock passes expiry |
| 45 | 1644 | Confirm a booking after hold expiry |

## Physical dictionary

Each declaration below lists column types, keys, indexes and checks. Migrations explicitly add InnoDB, utf8mb4 and utf8mb4_unicode_ci to the base tables. All SQL below is documentation. Use emit.sh to execute migrations.

```sql
CREATE TABLE provider_slots (
  slot_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  provider_id BIGINT UNSIGNED NOT NULL,
  starts_at DATETIME(6) NOT NULL,
  ends_at DATETIME(6) NOT NULL,
  capacity SMALLINT UNSIGNED NOT NULL DEFAULT 1,
  status ENUM('open','closed') NOT NULL DEFAULT 'open',
  UNIQUE(provider_id,slot_id),
  UNIQUE(provider_id,starts_at,ends_at),
  UNIQUE(slot_id,capacity),
  INDEX slot_calendar(provider_id,status,starts_at),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  CHECK (starts_at<ends_at AND capacity>0)
);
ALTER TABLE service_providers ADD UNIQUE KEY uq_provider_account(provider_id,user_id);
CREATE TABLE service_bookings (
  booking_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_code VARCHAR(40) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
  user_id BIGINT UNSIGNED NOT NULL,
  provider_id BIGINT UNSIGNED NOT NULL,
  technician_id BIGINT UNSIGNED NOT NULL,
  provider_service_id BIGINT UNSIGNED NOT NULL,
  address_id BIGINT UNSIGNED NOT NULL,
  idempotency_key VARBINARY(128) NOT NULL,
  request_hash VARBINARY(32) NOT NULL,
  address_snapshot JSON NOT NULL,
  service_snapshot JSON NOT NULL,
  inspection_fee_snapshot DECIMAL(10,2) NOT NULL,
  issue_tags JSON NOT NULL,
  problem_description VARCHAR(200) NOT NULL,
  urgency_type ENUM('scheduled','emergency') NOT NULL,
  slot_id BIGINT UNSIGNED,
  seat_no SMALLINT UNSIGNED,
  payment_method ENUM('cash','instapay') NOT NULL,
  status ENUM('pending','confirmed','en_route','inspecting','in_progress','completed','cancelled') NOT NULL DEFAULT 'pending',
  version INT UNSIGNED NOT NULL DEFAULT 1,
  changed_by_user_id BIGINT UNSIGNED NOT NULL,
  note_ar VARCHAR(300),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  completed_at DATETIME(6),
  UNIQUE(user_id,idempotency_key),
  UNIQUE(booking_id,user_id,provider_id),
  UNIQUE(booking_id,user_id,technician_id),
  UNIQUE(booking_id,provider_id,slot_id,seat_no),
  INDEX customer_orders(user_id,status,created_at DESC),
  INDEX provider_orders(provider_id,status,slot_id),
  FOREIGN KEY(user_id,address_id) REFERENCES user_addresses(user_id,address_id),
  FOREIGN KEY(provider_id,technician_id) REFERENCES service_providers(provider_id,user_id),
  FOREIGN KEY(provider_id,provider_service_id) REFERENCES provider_services(provider_id,provider_service_id),
  FOREIGN KEY(provider_id,slot_id) REFERENCES provider_slots(provider_id,slot_id),
  FOREIGN KEY(changed_by_user_id) REFERENCES users(user_id),
  CHECK (user_id<>technician_id AND changed_by_user_id IN (user_id,technician_id)),
  CHECK (OCTET_LENGTH(idempotency_key)>0 AND OCTET_LENGTH(request_hash)=32 AND TRIM(booking_code)<>''),
  CHECK (JSON_TYPE(address_snapshot)='OBJECT' AND JSON_LENGTH(address_snapshot)>0 AND JSON_TYPE(service_snapshot)='OBJECT' AND JSON_LENGTH(service_snapshot)>0),
  CHECK (inspection_fee_snapshot>=0 AND JSON_TYPE(issue_tags)='ARRAY' AND REGEXP_LIKE(problem_description,'[^[:space:]]')),
  CHECK ((urgency_type='scheduled' AND slot_id IS NOT NULL AND seat_no IS NOT NULL AND seat_no>0) OR
         (urgency_type='emergency' AND slot_id IS NULL AND seat_no IS NULL)),
  CHECK ((status='completed')=(completed_at IS NOT NULL) AND (completed_at IS NULL OR completed_at>=created_at))
);
CREATE TABLE slot_reservations (
  reservation_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT UNSIGNED NOT NULL UNIQUE,
  provider_id BIGINT UNSIGNED NOT NULL,
  slot_id BIGINT UNSIGNED NOT NULL,
  seat_no SMALLINT UNSIGNED NOT NULL,
  capacity SMALLINT UNSIGNED NOT NULL,
  status ENUM('held','confirmed','released','expired','consumed') NOT NULL,
  live_seat SMALLINT UNSIGNED GENERATED ALWAYS AS (IF(status IN ('released','expired'),NULL,seat_no)) STORED,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  expires_at DATETIME(6) NOT NULL,
  released_at DATETIME(6),
  UNIQUE(slot_id,live_seat),
  INDEX(status,expires_at),
  FOREIGN KEY(booking_id,provider_id,slot_id,seat_no) REFERENCES service_bookings(booking_id,provider_id,slot_id,seat_no),
  FOREIGN KEY(slot_id,capacity) REFERENCES provider_slots(slot_id,capacity),
  CHECK (seat_no BETWEEN 1 AND capacity AND expires_at>created_at),
  CHECK ((status IN ('released','expired'))=(released_at IS NOT NULL) AND (released_at IS NULL OR released_at>=created_at))
);
CREATE TABLE booking_photos (
  photo_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT UNSIGNED NOT NULL,
  image_url VARCHAR(1024) NOT NULL,
  uploaded_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY(booking_id) REFERENCES service_bookings(booking_id),
  CHECK (TRIM(image_url)<>'')
);
CREATE TABLE booking_pins (
  pin_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT UNSIGNED NOT NULL,
  purpose ENUM('arrival') NOT NULL DEFAULT 'arrival',
  verification_pin_hash VARBINARY(32) NOT NULL,
  key_version SMALLINT UNSIGNED NOT NULL,
  attempts TINYINT UNSIGNED NOT NULL DEFAULT 0,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  expires_at DATETIME(6) NOT NULL,
  consumed_at DATETIME(6),
  invalidated_at DATETIME(6),
  open_guard TINYINT GENERATED ALWAYS AS (IF(consumed_at IS NULL AND invalidated_at IS NULL,1,NULL)) STORED,
  UNIQUE(booking_id,purpose,open_guard),
  INDEX(expires_at),
  FOREIGN KEY(booking_id) REFERENCES service_bookings(booking_id),
  CHECK (OCTET_LENGTH(verification_pin_hash)=32 AND key_version>0 AND attempts<=5),
  CHECK (expires_at>created_at AND expires_at<=created_at+INTERVAL 15 MINUTE),
  CHECK (consumed_at IS NULL OR (invalidated_at IS NULL AND attempts<5 AND consumed_at>=created_at AND consumed_at<expires_at)),
  CHECK (invalidated_at IS NULL OR invalidated_at>=created_at)
);
CREATE TABLE booking_tracking (
  booking_id BIGINT UNSIGNED PRIMARY KEY,
  technician_location POINT NOT NULL SRID 4326,
  eta_minutes SMALLINT UNSIGNED NOT NULL,
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  FOREIGN KEY(booking_id) REFERENCES service_bookings(booking_id)
);
CREATE TABLE booking_status_history (
  history_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT UNSIGNED NOT NULL,
  version INT UNSIGNED NOT NULL,
  from_status ENUM('pending','confirmed','en_route','inspecting','in_progress','completed','cancelled'),
  to_status ENUM('pending','confirmed','en_route','inspecting','in_progress','completed','cancelled') NOT NULL,
  changed_by_user_id BIGINT UNSIGNED NOT NULL,
  note_ar VARCHAR(300),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE(booking_id,version),
  FOREIGN KEY(booking_id) REFERENCES service_bookings(booking_id),
  FOREIGN KEY(changed_by_user_id) REFERENCES users(user_id),
  CHECK ((version=1 AND from_status IS NULL AND to_status='pending') OR
    (version>1 AND from_status IS NOT NULL AND (
      (from_status='pending' AND to_status IN ('confirmed','cancelled')) OR
      (from_status='confirmed' AND to_status IN ('en_route','cancelled')) OR
      (from_status='en_route' AND to_status IN ('inspecting','cancelled')) OR
      (from_status='inspecting' AND to_status IN ('in_progress','completed')) OR
      (from_status='in_progress' AND to_status='completed'))))
);
CREATE TABLE booking_messages (
  message_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT UNSIGNED NOT NULL,
  customer_id BIGINT UNSIGNED NOT NULL,
  technician_id BIGINT UNSIGNED NOT NULL,
  sender_user_id BIGINT UNSIGNED NOT NULL,
  body_text TEXT NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX thread_order(booking_id,created_at,message_id),
  FOREIGN KEY(booking_id,customer_id,technician_id) REFERENCES service_bookings(booking_id,user_id,technician_id),
  FOREIGN KEY(sender_user_id) REFERENCES users(user_id),
  CHECK (sender_user_id IN (customer_id,technician_id) AND is_read IN (0,1) AND REGEXP_LIKE(body_text,'[^[:space:]]'))
);
CREATE SQL SECURITY INVOKER VIEW provider_slot_counts AS
SELECT s.slot_id,s.provider_id,s.starts_at,s.ends_at,s.capacity,s.status,
 (SELECT COUNT(*) FROM slot_reservations r WHERE r.slot_id=s.slot_id AND r.live_seat IS NOT NULL) AS reserved_count
FROM provider_slots s;
```
