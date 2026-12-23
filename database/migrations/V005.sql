SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_005()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=5 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=5 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>4 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(5,@migration_sha);
CREATE TABLE emergency_contacts (
  contact_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  governorate_id BIGINT UNSIGNED NOT NULL,
  title_ar VARCHAR(140) NOT NULL,
  phone_number VARCHAR(20) CHARACTER SET ascii NOT NULL,
  category VARCHAR(60) NOT NULL,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  INDEX(governorate_id, sort_order),
  FOREIGN KEY(governorate_id) REFERENCES governorates(governorate_id),
  CHECK (TRIM(title_ar)<>'' AND REGEXP_LIKE(phone_number,'^[+]?[0-9]{3,15}$'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE starter_checklist_items (
  checklist_item_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  governorate_id BIGINT UNSIGNED NOT NULL,
  title_ar VARCHAR(160) NOT NULL,
  description_ar TEXT NOT NULL,
  priority ENUM('required','optional') NOT NULL,
  linked_route VARCHAR(128),
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE(governorate_id,checklist_item_id),
  INDEX(governorate_id,sort_order),
  FOREIGN KEY(governorate_id) REFERENCES governorates(governorate_id),
  CHECK (TRIM(title_ar)<>'' AND TRIM(description_ar)<>'')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE user_checklist_progress (
  user_id BIGINT UNSIGNED NOT NULL,
  checklist_item_id BIGINT UNSIGNED NOT NULL,
  governorate_id BIGINT UNSIGNED NOT NULL,
  is_completed BOOLEAN NOT NULL DEFAULT FALSE,
  completed_at DATETIME(6),
  PRIMARY KEY(user_id,checklist_item_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(governorate_id,checklist_item_id) REFERENCES starter_checklist_items(governorate_id,checklist_item_id),
  CHECK (is_completed IN (0,1) AND is_completed=(completed_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE local_tips (
  tip_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED,
  title_ar VARCHAR(160) NOT NULL,
  body_ar TEXT NOT NULL,
  author_label VARCHAR(100) NOT NULL,
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  INDEX(governorate_id,neighborhood_id,updated_at),
  FOREIGN KEY(governorate_id) REFERENCES governorates(governorate_id),
  FOREIGN KEY(governorate_id,neighborhood_id) REFERENCES neighborhoods(governorate_id,neighborhood_id),
  CHECK (TRIM(title_ar)<>'' AND TRIM(body_ar)<>'')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=5;
END$$
DELIMITER ;
CALL gh_apply_005();
DROP PROCEDURE gh_apply_005;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
