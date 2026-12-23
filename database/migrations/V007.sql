SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_007()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=7 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=7 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>6 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(7,@migration_sha);
ALTER TABLE service_providers
  ADD rating_sum BIGINT UNSIGNED NOT NULL DEFAULT 0,
  ADD reviews_count INT UNSIGNED NOT NULL DEFAULT 0,
  ADD completed_jobs_count INT UNSIGNED NOT NULL DEFAULT 0,
  ADD avg_rating DECIMAL(3,2) GENERATED ALWAYS AS
    (IF(reviews_count=0,0,ROUND(rating_sum/reviews_count,2))) STORED,
  ADD CHECK (rating_sum BETWEEN reviews_count AND 5*reviews_count AND reviews_count<=completed_jobs_count),
  ADD INDEX provider_filter(governorate_id,neighborhood_id,category_id,availability_status,avg_rating DESC),
  ADD INDEX approved_directory(verification_status,governorate_id,category_id,avg_rating DESC,provider_id),
  ADD SPATIAL INDEX provider_geo(location);
ALTER TABLE places
  ADD reviews_count INT UNSIGNED NOT NULL DEFAULT 0,
  ADD avg_rating DECIMAL(3,2) NOT NULL DEFAULT 0,
  ADD CHECK ((reviews_count=0 AND avg_rating=0) OR (reviews_count>0 AND avg_rating BETWEEN 1 AND 5)),
  ADD search_ar TEXT GENERATED ALWAYS AS (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CONCAT(name_ar,' ',address_ar),'أ','ا'),'إ','ا'),'آ','ا'),'ـ',''),'ً',''),'ٌ',''),'ٍ',''),'َ',''),'ُ',''),'ِ',''),'ّ',''),'ْ','')) STORED,
  ADD INDEX place_filter(governorate_id,neighborhood_id,category_id,is_verified,avg_rating DESC),
  ADD SPATIAL INDEX place_geo(location),
  ADD FULLTEXT INDEX place_words(search_ar);
CREATE TABLE provider_search_documents (
  provider_id BIGINT UNSIGNED PRIMARY KEY,
  display_name_ar VARCHAR(160) NOT NULL,
  bio_ar TEXT NOT NULL,
  services_ar TEXT NOT NULL,
  search_ar MEDIUMTEXT GENERATED ALWAYS AS (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CONCAT(display_name_ar,' ',bio_ar,' ',services_ar),'أ','ا'),'إ','ا'),'آ','ا'),'ـ',''),'ً',''),'ٌ',''),'ٍ',''),'َ',''),'ُ',''),'ِ',''),'ّ',''),'ْ','')) STORED,
  source_version BIGINT UNSIGNED NOT NULL,
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  FULLTEXT INDEX provider_words(search_ar),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  CHECK (source_version>0 AND TRIM(display_name_ar)<>'')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=7;
END$$
DELIMITER ;
CALL gh_apply_007();
DROP PROCEDURE gh_apply_007;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
