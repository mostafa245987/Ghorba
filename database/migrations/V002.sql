SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_002()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=2 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=2 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(2,@migration_sha);
CREATE TABLE governorates (
  governorate_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name_ar VARCHAR(100) NOT NULL UNIQUE,
  center POINT NOT NULL SRID 4326,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  CHECK (CHAR_LENGTH(TRIM(name_ar)) > 0 AND is_active IN (0,1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE neighborhoods (
  neighborhood_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  governorate_id BIGINT UNSIGNED NOT NULL,
  name_ar VARCHAR(120) NOT NULL,
  center POINT NOT NULL SRID 4326,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  UNIQUE (governorate_id, neighborhood_id),
  UNIQUE (governorate_id, name_ar),
  FOREIGN KEY (governorate_id) REFERENCES governorates(governorate_id),
  CHECK (CHAR_LENGTH(TRIM(name_ar)) > 0 AND is_active IN (0,1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=2;
END$$
DELIMITER ;
CALL gh_apply_002();
DROP PROCEDURE gh_apply_002;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
