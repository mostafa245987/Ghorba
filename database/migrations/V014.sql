SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_014()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=14 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=14 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>13 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(14,@migration_sha);
CREATE TABLE roommate_profiles (
  profile_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL UNIQUE,
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED NOT NULL,
  budget_min DECIMAL(10,2) NOT NULL DEFAULT 0,
  budget_max DECIMAL(10,2) NOT NULL,
  habits TEXT,
  bio_ar TEXT,
  quiet_level TINYINT UNSIGNED NOT NULL,
  preferred_quiet_min TINYINT UNSIGNED NOT NULL DEFAULT 1,
  preferred_quiet_max TINYINT UNSIGNED NOT NULL DEFAULT 5,
  move_in_date DATE NOT NULL,
  visibility ENUM('private','visible','paused') NOT NULL DEFAULT 'private',
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  INDEX roommate_filter(governorate_id,neighborhood_id,visibility,budget_max,quiet_level),
  INDEX roommate_move(governorate_id,neighborhood_id,visibility,move_in_date),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(governorate_id,neighborhood_id) REFERENCES neighborhoods(governorate_id,neighborhood_id),
  CHECK (budget_min>=0 AND budget_max>0 AND budget_max>=budget_min),
  CHECK (quiet_level BETWEEN 1 AND 5 AND preferred_quiet_min BETWEEN 1 AND 5 AND preferred_quiet_max BETWEEN preferred_quiet_min AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE lifestyle_tags (
  tag_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slug VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
  name_ar VARCHAR(100) NOT NULL UNIQUE,
  CHECK (REGEXP_LIKE(slug,'^[a-z0-9]+(-[a-z0-9]+)*$') AND REGEXP_LIKE(name_ar,'[^[:space:]]'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE roommate_profile_tags (
  profile_id BIGINT UNSIGNED NOT NULL,
  tag_id BIGINT UNSIGNED NOT NULL,
  tag_role ENUM('self','preferred') NOT NULL,
  PRIMARY KEY(profile_id,tag_id,tag_role),
  INDEX trait_profiles(tag_id,tag_role,profile_id),
  FOREIGN KEY(profile_id) REFERENCES roommate_profiles(profile_id),
  FOREIGN KEY(tag_id) REFERENCES lifestyle_tags(tag_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE SQL SECURITY INVOKER VIEW visible_roommates AS
SELECT r.profile_id,r.governorate_id,r.neighborhood_id,r.budget_min,r.budget_max,r.quiet_level,r.move_in_date
FROM roommate_profiles r JOIN users u ON u.user_id=r.user_id
WHERE r.visibility='visible' AND u.status='active';
CREATE TABLE budget_categories (
  category_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slug VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
  name_ar VARCHAR(100) NOT NULL UNIQUE,
  icon_key VARCHAR(80) NOT NULL,
  CHECK (REGEXP_LIKE(slug,'^[a-z0-9]+(-[a-z0-9]+)*$') AND REGEXP_LIKE(name_ar,'[^[:space:]]'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE budget_items (
  expense_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  category_id BIGINT UNSIGNED NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  expense_date DATE NOT NULL,
  notes_ar VARCHAR(500),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  INDEX budget_month(user_id,expense_date,category_id),
  INDEX budget_category(user_id,category_id,expense_date),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(category_id) REFERENCES budget_categories(category_id),
  CHECK (amount>0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE SQL SECURITY INVOKER VIEW budget_monthly_totals AS
SELECT user_id,EXTRACT(YEAR_MONTH FROM expense_date) AS year_month_key,SUM(amount) AS total_egp
FROM budget_items GROUP BY user_id,EXTRACT(YEAR_MONTH FROM expense_date);
CREATE SQL SECURITY INVOKER VIEW budget_monthly_categories AS
SELECT user_id,EXTRACT(YEAR_MONTH FROM expense_date) AS year_month_key,category_id,SUM(amount) AS total_egp
FROM budget_items GROUP BY user_id,EXTRACT(YEAR_MONTH FROM expense_date),category_id;
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=14;
END$$
DELIMITER ;
CALL gh_apply_014();
DROP PROCEDURE gh_apply_014;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
