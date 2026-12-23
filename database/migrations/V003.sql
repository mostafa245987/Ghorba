SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_003()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=3 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=3 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>2 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(3,@migration_sha);
CREATE TABLE users (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE user_addresses (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE otp_verifications (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE auth_sessions (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE session_refresh_tokens (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=3;
END$$
DELIMITER ;
CALL gh_apply_003();
DROP PROCEDURE gh_apply_003;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
