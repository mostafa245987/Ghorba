SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_006()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=6 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=6 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>5 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(6,@migration_sha);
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE provider_portfolio_media (
  media_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  provider_id BIGINT UNSIGNED NOT NULL,
  image_url VARCHAR(1024) NOT NULL,
  caption_ar VARCHAR(250),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX(provider_id,created_at),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  CHECK (TRIM(image_url)<>'')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE saved_providers (
  user_id BIGINT UNSIGNED NOT NULL,
  provider_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY(user_id,provider_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE saved_places (
  user_id BIGINT UNSIGNED NOT NULL,
  place_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY(user_id,place_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(place_id) REFERENCES places(place_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=6;
END$$
DELIMITER ;
CALL gh_apply_006();
DROP PROCEDURE gh_apply_006;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
