SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_009()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=9 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=9 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>8 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(9,@migration_sha);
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
END$$
DELIMITER ;
CALL gh_apply_009();
DROP PROCEDURE gh_apply_009;
DELIMITER $$
CREATE TRIGGER IF NOT EXISTS gh_slot_insert BEFORE INSERT ON provider_slots FOR EACH ROW
BEGIN
  DECLARE owner_id BIGINT UNSIGNED;
  DECLARE conflict_id BIGINT UNSIGNED;
  SELECT provider_id INTO owner_id FROM service_providers WHERE provider_id=NEW.provider_id FOR UPDATE;
  SELECT slot_id INTO conflict_id FROM provider_slots
    WHERE provider_id=NEW.provider_id AND starts_at<NEW.ends_at AND ends_at>NEW.starts_at LIMIT 1 FOR SHARE;
  IF conflict_id IS NOT NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Overlapping provider window'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_slot_update BEFORE UPDATE ON provider_slots FOR EACH ROW
BEGIN
  IF NEW.slot_id<>OLD.slot_id OR NEW.provider_id<>OLD.provider_id OR NEW.starts_at<>OLD.starts_at OR NEW.ends_at<>OLD.ends_at OR NEW.capacity<>OLD.capacity THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Only slot status can change';
  END IF;
END$$
DELIMITER ;
UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=9 AND applied_at IS NULL AND body_sha256=@migration_sha;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
