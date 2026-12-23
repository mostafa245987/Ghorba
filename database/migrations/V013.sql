SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_013()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=13 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=13 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>12 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(13,@migration_sha);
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE housing_media (
  media_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  listing_id BIGINT UNSIGNED NOT NULL,
  image_url VARCHAR(1024) NOT NULL,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE(listing_id,sort_order),
  FOREIGN KEY(listing_id) REFERENCES housing_listings(listing_id),
  CHECK (REGEXP_LIKE(image_url,'[^[:space:]]'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE saved_housing_listings (
  user_id BIGINT UNSIGNED NOT NULL,
  listing_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY(user_id,listing_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(listing_id) REFERENCES housing_listings(listing_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE SQL SECURITY INVOKER VIEW public_housing AS
SELECT h.listing_id,h.governorate_id,h.neighborhood_id,h.title_ar,h.rent_price,h.furnishing,
 h.property_type,h.area_sqm,h.bedrooms,h.available_from,h.available_until
FROM housing_listings h JOIN users u ON u.user_id=h.owner_id
WHERE h.status='published' AND u.status='active' AND (h.available_until IS NULL OR h.available_until>=UTC_DATE());
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=13;
END$$
DELIMITER ;
CALL gh_apply_013();
DROP PROCEDURE gh_apply_013;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
