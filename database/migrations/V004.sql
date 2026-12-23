SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_004()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=4 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=4 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>3 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(4,@migration_sha);
CREATE TABLE idempotency_requests (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE outbox_events (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE outbox_delivery_attempts (
  attempt_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  event_id BIGINT UNSIGNED NOT NULL,
  attempt_number INT UNSIGNED NOT NULL,
  result ENUM('success','retry','permanent_failure') NOT NULL,
  error_code VARCHAR(64) CHARACTER SET ascii,
  attempted_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE(event_id,attempt_number),
  FOREIGN KEY(event_id) REFERENCES outbox_events(event_id),
  CHECK (attempt_number>0 AND (result<>'success' OR error_code IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=4;
END$$
DELIMITER ;
CALL gh_apply_004();
DROP PROCEDURE gh_apply_004;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
