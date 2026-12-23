SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_010()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=10 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=10 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>9 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(10,@migration_sha);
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE booking_photos (
  photo_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT UNSIGNED NOT NULL,
  image_url VARCHAR(1024) NOT NULL,
  uploaded_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY(booking_id) REFERENCES service_bookings(booking_id),
  CHECK (TRIM(image_url)<>'')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE booking_tracking (
  booking_id BIGINT UNSIGNED PRIMARY KEY,
  technician_location POINT NOT NULL SRID 4326,
  eta_minutes SMALLINT UNSIGNED NOT NULL,
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  FOREIGN KEY(booking_id) REFERENCES service_bookings(booking_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE SQL SECURITY INVOKER VIEW provider_slot_counts AS
SELECT s.slot_id,s.provider_id,s.starts_at,s.ends_at,s.capacity,s.status,
 (SELECT COUNT(*) FROM slot_reservations r WHERE r.slot_id=s.slot_id AND r.live_seat IS NOT NULL) AS reserved_count
FROM provider_slots s;
END$$
DELIMITER ;
CALL gh_apply_010();
DROP PROCEDURE gh_apply_010;
DELIMITER $$
CREATE TRIGGER IF NOT EXISTS gh_booking_start BEFORE INSERT ON service_bookings FOR EACH ROW
BEGIN
  IF NEW.status<>'pending' OR NEW.version<>1 OR NEW.changed_by_user_id<>NEW.user_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Booking must start pending at version one by customer';
  END IF;
  SET NEW.created_at=NOW(6), NEW.updated_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_booking_created AFTER INSERT ON service_bookings FOR EACH ROW
BEGIN
  DECLARE cap SMALLINT UNSIGNED;
  DECLARE starts DATETIME(6);
  IF NEW.slot_id IS NOT NULL THEN
    SELECT capacity,starts_at INTO cap,starts FROM provider_slots WHERE slot_id=NEW.slot_id AND status='open' FOR UPDATE;
    IF cap IS NULL OR starts<=NOW(6) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Unavailable slot'; END IF;
    INSERT INTO slot_reservations(booking_id,provider_id,slot_id,seat_no,capacity,status,expires_at)
      VALUES(NEW.booking_id,NEW.provider_id,NEW.slot_id,NEW.seat_no,cap,'held',LEAST(starts,NOW(6)+INTERVAL 15 MINUTE));
  END IF;
  INSERT INTO booking_status_history(booking_id,version,from_status,to_status,changed_by_user_id,note_ar)
    VALUES(NEW.booking_id,NEW.version,NULL,NEW.status,NEW.changed_by_user_id,NEW.note_ar);
END$$
CREATE TRIGGER IF NOT EXISTS gh_booking_change BEFORE UPDATE ON service_bookings FOR EACH ROW
BEGIN
  IF NOT (OLD.booking_id<=>NEW.booking_id) OR
    NOT (OLD.booking_code<=>NEW.booking_code) OR
    NOT (OLD.user_id<=>NEW.user_id) OR
    NOT (OLD.provider_id<=>NEW.provider_id) OR
    NOT (OLD.technician_id<=>NEW.technician_id) OR
    NOT (OLD.provider_service_id<=>NEW.provider_service_id) OR
    NOT (OLD.address_id<=>NEW.address_id) OR
    NOT (OLD.idempotency_key<=>NEW.idempotency_key) OR
    NOT (OLD.request_hash<=>NEW.request_hash) OR
    NOT (OLD.address_snapshot<=>NEW.address_snapshot) OR
    NOT (OLD.service_snapshot<=>NEW.service_snapshot) OR
    NOT (OLD.inspection_fee_snapshot<=>NEW.inspection_fee_snapshot) OR
    NOT (OLD.issue_tags<=>NEW.issue_tags) OR
    NOT (OLD.problem_description<=>NEW.problem_description) OR
    NOT (OLD.urgency_type<=>NEW.urgency_type) OR
    NOT (OLD.slot_id<=>NEW.slot_id) OR
    NOT (OLD.seat_no<=>NEW.seat_no) OR
    NOT (OLD.payment_method<=>NEW.payment_method) OR
    NOT (OLD.created_at<=>NEW.created_at) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable booking terms';
  END IF;
  IF NEW.status=OLD.status OR OLD.status IN ('completed','cancelled') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='No repeat or terminal transition';
  END IF;
  IF NEW.status='inspecting' AND NOT EXISTS(SELECT 1 FROM booking_pins WHERE booking_id=OLD.booking_id AND consumed_at IS NOT NULL AND expires_at>NOW(6)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Consumed arrival challenge required';
  END IF;
  SET NEW.version=OLD.version+1, NEW.updated_at=NOW(6), NEW.completed_at=IF(NEW.status='completed',NOW(6),NULL);
END$$
CREATE TRIGGER IF NOT EXISTS gh_booking_changed AFTER UPDATE ON service_bookings FOR EACH ROW
BEGIN
  INSERT INTO booking_status_history(booking_id,version,from_status,to_status,changed_by_user_id,note_ar)
    VALUES(NEW.booking_id,NEW.version,OLD.status,NEW.status,NEW.changed_by_user_id,NEW.note_ar);
  IF NEW.slot_id IS NOT NULL AND NEW.status IN ('confirmed','completed','cancelled') THEN
    UPDATE slot_reservations SET
      released_at=IF(NEW.status='cancelled',NOW(6),NULL),
      status=CASE WHEN NEW.status='confirmed' THEN 'confirmed' WHEN NEW.status='completed' THEN 'consumed'
        WHEN status='held' AND expires_at<=NOW(6) THEN 'expired' ELSE 'released' END
      WHERE booking_id=NEW.booking_id;
    IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Reservation missing or unchanged'; END IF;
  END IF;
  IF NEW.status IN ('cancelled','completed','inspecting') THEN
    DELETE FROM booking_tracking WHERE booking_id=NEW.booking_id;
    UPDATE booking_pins SET invalidated_at=NOW(6) WHERE booking_id=NEW.booking_id AND open_guard=1;
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_reservation_change BEFORE UPDATE ON slot_reservations FOR EACH ROW
BEGIN
  DECLARE state_now VARCHAR(20);
  SELECT status INTO state_now FROM service_bookings WHERE booking_id=OLD.booking_id;
  IF NOT (OLD.booking_id<=>NEW.booking_id) OR
    NOT (OLD.reservation_id<=>NEW.reservation_id) OR
    NOT (OLD.provider_id<=>NEW.provider_id) OR
    NOT (OLD.slot_id<=>NEW.slot_id) OR
    NOT (OLD.seat_no<=>NEW.seat_no) OR
    NOT (OLD.capacity<=>NEW.capacity) OR
    NOT (OLD.created_at<=>NEW.created_at) OR
    NOT (OLD.expires_at<=>NEW.expires_at) OR
     NOT ((OLD.status='held' AND NEW.status='confirmed' AND state_now='confirmed' AND NOW(6)<OLD.expires_at) OR
       (OLD.status IN ('held','confirmed') AND NEW.status IN ('released','expired') AND state_now='cancelled') OR
       (OLD.status='confirmed' AND NEW.status='consumed' AND state_now='completed')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid reservation change or expired hold';
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_history_insert BEFORE INSERT ON booking_status_history FOR EACH ROW
BEGIN
  IF NOT EXISTS(SELECT 1 FROM service_bookings WHERE booking_id=NEW.booking_id AND version=NEW.version AND status=NEW.to_status AND changed_by_user_id=NEW.changed_by_user_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='History must match current booking';
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_pin_start BEFORE INSERT ON booking_pins FOR EACH ROW
BEGIN
  DECLARE current_state VARCHAR(20);
  SELECT status INTO current_state FROM service_bookings WHERE booking_id=NEW.booking_id FOR UPDATE;
  IF current_state<>'en_route' OR NEW.consumed_at IS NOT NULL OR NEW.invalidated_at IS NOT NULL OR NEW.attempts<>0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Arrival challenge must start open en route';
  END IF;
  SET NEW.created_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_pin_change BEFORE UPDATE ON booking_pins FOR EACH ROW
BEGIN
  IF OLD.consumed_at IS NOT NULL OR OLD.invalidated_at IS NOT NULL OR NEW.attempts<OLD.attempts OR
    NOT (OLD.pin_id<=>NEW.pin_id) OR
    NOT (OLD.booking_id<=>NEW.booking_id) OR
    NOT (OLD.purpose<=>NEW.purpose) OR
    NOT (OLD.verification_pin_hash<=>NEW.verification_pin_hash) OR
    NOT (OLD.key_version<=>NEW.key_version) OR
    NOT (OLD.created_at<=>NEW.created_at) OR
    NOT (OLD.expires_at<=>NEW.expires_at) OR
    (NEW.consumed_at IS NOT NULL AND (NOW(6)>=OLD.expires_at OR NEW.consumed_at>NOW(6))) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Closed, expired or invalid PIN mutation';
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_tracking_insert BEFORE INSERT ON booking_tracking FOR EACH ROW
BEGIN
  DECLARE current_state VARCHAR(20);
  SELECT status INTO current_state FROM service_bookings WHERE booking_id=NEW.booking_id FOR UPDATE;
  IF current_state<>'en_route' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Tracking only while en route'; END IF;
  SET NEW.updated_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_tracking_update BEFORE UPDATE ON booking_tracking FOR EACH ROW
BEGIN
  DECLARE current_state VARCHAR(20);
  SELECT status INTO current_state FROM service_bookings WHERE booking_id=NEW.booking_id FOR UPDATE;
  IF current_state<>'en_route' OR NEW.booking_id<>OLD.booking_id THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Tracking only while en route'; END IF;
  SET NEW.updated_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_no_update_booking_status_history BEFORE UPDATE ON booking_status_history FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Protected booking data'$$
CREATE TRIGGER IF NOT EXISTS gh_no_delete_booking_status_history BEFORE DELETE ON booking_status_history FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Protected booking data'$$
CREATE TRIGGER IF NOT EXISTS gh_no_delete_booking_pins BEFORE DELETE ON booking_pins FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Protected booking data'$$
CREATE TRIGGER IF NOT EXISTS gh_no_delete_slot_reservations BEFORE DELETE ON slot_reservations FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Protected booking data'$$
CREATE TRIGGER IF NOT EXISTS gh_no_delete_service_bookings BEFORE DELETE ON service_bookings FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Protected booking data'$$
DELIMITER ;
UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=10 AND applied_at IS NULL AND body_sha256=@migration_sha;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
