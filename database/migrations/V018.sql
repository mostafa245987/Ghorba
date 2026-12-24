SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_018()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=18 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=18 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>17 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(18,@migration_sha);
-- A review refines the existing provider target. V015 still enforces one target.
  ALTER TABLE provider_reviews ADD UNIQUE KEY uq_review_provider(review_id,provider_id);
  ALTER TABLE moderation_reports
    ADD review_id BIGINT UNSIGNED,
    ADD CONSTRAINT ck_review_context CHECK (review_id IS NULL OR provider_id IS NOT NULL),
    ADD CONSTRAINT fk_report_review FOREIGN KEY(review_id,provider_id)
      REFERENCES provider_reviews(review_id,provider_id);
END$$
CALL gh_apply_018()$$
DROP PROCEDURE gh_apply_018$$
CREATE TRIGGER IF NOT EXISTS gh_keep_review_target BEFORE UPDATE ON moderation_reports FOR EACH ROW
BEGIN
  IF NOT (OLD.review_id<=>NEW.review_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable review target';
  END IF;
END$$
DELIMITER ;
UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6)
 WHERE version_no=18 AND applied_at IS NULL AND body_sha256=@migration_sha;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
