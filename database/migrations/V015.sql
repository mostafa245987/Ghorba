SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_015()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=15 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=15 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>14 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(15,@migration_sha);
CREATE TABLE moderation_reports (
  report_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  reporter_user_id BIGINT UNSIGNED NOT NULL,
  provider_id BIGINT UNSIGNED,
  place_id BIGINT UNSIGNED,
  post_id BIGINT UNSIGNED,
  answer_id BIGINT UNSIGNED,
  booking_id BIGINT UNSIGNED,
  housing_listing_id BIGINT UNSIGNED,
  category VARCHAR(80) NOT NULL,
  description TEXT NOT NULL,
  status ENUM('open','under_review','resolved','dismissed') NOT NULL DEFAULT 'open',
  reviewed_by_admin_id BIGINT UNSIGNED,
  reviewer_role ENUM('user','provider','admin') NOT NULL DEFAULT 'admin',
  resolution_note VARCHAR(500),
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  reviewed_at DATETIME(6),
  resolved_at DATETIME(6),
  revision INT UNSIGNED NOT NULL DEFAULT 0,
  INDEX report_queue(status,created_at,report_id),
  INDEX reporter_timeline(reporter_user_id,created_at),
  FOREIGN KEY(reporter_user_id) REFERENCES users(user_id),
  FOREIGN KEY(reviewed_by_admin_id,reviewer_role) REFERENCES users(user_id,role),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  FOREIGN KEY(place_id) REFERENCES places(place_id),
  FOREIGN KEY(post_id) REFERENCES community_posts(post_id),
  FOREIGN KEY(answer_id) REFERENCES community_answers(answer_id),
  FOREIGN KEY(booking_id) REFERENCES service_bookings(booking_id),
  FOREIGN KEY(housing_listing_id) REFERENCES housing_listings(listing_id),
  CHECK ((provider_id IS NOT NULL)+(place_id IS NOT NULL)+(post_id IS NOT NULL)+(answer_id IS NOT NULL)+(booking_id IS NOT NULL)+(housing_listing_id IS NOT NULL)=1),
  CHECK (reviewer_role='admin' AND REGEXP_LIKE(category,'[^[:space:]]') AND REGEXP_LIKE(description,'[^[:space:]]')),
  CHECK ((status='open' AND revision=0 AND reviewed_by_admin_id IS NULL AND reviewed_at IS NULL AND resolved_at IS NULL AND resolution_note IS NULL)
    OR (status='under_review' AND revision=1 AND reviewed_by_admin_id IS NOT NULL AND reviewed_at IS NOT NULL AND reviewed_at>=created_at AND resolved_at IS NULL AND resolution_note IS NULL)
    OR (status IN ('resolved','dismissed') AND revision=2 AND reviewed_by_admin_id IS NOT NULL AND reviewed_at IS NOT NULL AND reviewed_at>=created_at AND resolved_at IS NOT NULL AND resolved_at>=reviewed_at AND resolution_note IS NOT NULL AND REGEXP_LIKE(resolution_note,'[^[:space:]]')))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE moderation_audit_logs (
  audit_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  actor_admin_id BIGINT UNSIGNED NOT NULL,
  actor_role ENUM('user','provider','admin') NOT NULL DEFAULT 'admin',
  action_type ENUM('report_review','report_resolved','report_dismissed','provider_verification','post_moderation','answer_moderation','housing_moderation') NOT NULL,
  report_id BIGINT UNSIGNED,
  provider_id BIGINT UNSIGNED,
  post_id BIGINT UNSIGNED,
  answer_id BIGINT UNSIGNED,
  housing_listing_id BIGINT UNSIGNED,
  target_revision INT UNSIGNED NOT NULL,
  previous_state JSON NOT NULL,
  new_state JSON NOT NULL,
  reason VARCHAR(500) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX admin_timeline(actor_admin_id,created_at),
  FOREIGN KEY(actor_admin_id,actor_role) REFERENCES users(user_id,role),
  UNIQUE(report_id,target_revision),
  FOREIGN KEY(report_id) REFERENCES moderation_reports(report_id),
  UNIQUE(provider_id,target_revision),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id),
  UNIQUE(post_id,target_revision),
  FOREIGN KEY(post_id) REFERENCES community_posts(post_id),
  UNIQUE(answer_id,target_revision),
  FOREIGN KEY(answer_id) REFERENCES community_answers(answer_id),
  UNIQUE(housing_listing_id,target_revision),
  FOREIGN KEY(housing_listing_id) REFERENCES housing_listings(listing_id),
  CHECK ((report_id IS NOT NULL)+(provider_id IS NOT NULL)+(post_id IS NOT NULL)+(answer_id IS NOT NULL)+(housing_listing_id IS NOT NULL)=1),
  CHECK ((report_id IS NOT NULL AND action_type IN ('report_review','report_resolved','report_dismissed'))
    OR (provider_id IS NOT NULL AND action_type='provider_verification')
    OR (post_id IS NOT NULL AND action_type='post_moderation')
    OR (answer_id IS NOT NULL AND action_type='answer_moderation')
    OR (housing_listing_id IS NOT NULL AND action_type='housing_moderation')),
  CHECK (actor_role='admin' AND target_revision>0 AND REGEXP_LIKE(reason,'[^[:space:]]')
    AND JSON_TYPE(previous_state)='OBJECT' AND JSON_TYPE(new_state)='OBJECT' AND previous_state<>new_state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
END$$
DELIMITER ;
CALL gh_apply_015();
DROP PROCEDURE gh_apply_015;
DELIMITER $$
CREATE TRIGGER IF NOT EXISTS gh_report_start BEFORE INSERT ON moderation_reports FOR EACH ROW
BEGIN
  IF NEW.status<>'open' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Start report open'; END IF;
  IF NEW.booking_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM service_bookings WHERE booking_id=NEW.booking_id AND NEW.reporter_user_id IN (user_id,technician_id) FOR SHARE)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Booking participant required'; END IF;
  SET NEW.created_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_report_step BEFORE UPDATE ON moderation_reports FOR EACH ROW
BEGIN
  IF NOT (OLD.report_id<=>NEW.report_id) OR
    NOT (OLD.reporter_user_id<=>NEW.reporter_user_id) OR
    NOT (OLD.created_at<=>NEW.created_at) OR
    NOT (OLD.provider_id<=>NEW.provider_id) OR
    NOT (OLD.place_id<=>NEW.place_id) OR
    NOT (OLD.post_id<=>NEW.post_id) OR
    NOT (OLD.answer_id<=>NEW.answer_id) OR
    NOT (OLD.booking_id<=>NEW.booking_id) OR
    NOT (OLD.housing_listing_id<=>NEW.housing_listing_id)
    OR BINARY OLD.category<>BINARY NEW.category OR BINARY OLD.description<>BINARY NEW.description
    OR NOT ((OLD.status='open' AND NEW.status='under_review') OR (OLD.status='under_review' AND NEW.status IN ('resolved','dismissed')))
    OR NOT EXISTS(SELECT 1 FROM users WHERE user_id=NEW.reviewed_by_admin_id AND role='admin' AND status='active' FOR SHARE) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid report action or reviewer'; END IF;
  SET NEW.revision=OLD.revision+1, NEW.reviewed_at=IF(OLD.status='open',NOW(6),OLD.reviewed_at), NEW.resolved_at=IF(OLD.status='open',NULL,NOW(6));
END$$
CREATE TRIGGER IF NOT EXISTS gh_audit_validate BEFORE INSERT ON moderation_audit_logs FOR EACH ROW
BEGIN
  IF NOT EXISTS(SELECT 1 FROM users WHERE user_id=NEW.actor_admin_id AND role='admin' AND status='active' FOR SHARE) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Active admin required'; END IF;
  IF NEW.report_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM moderation_reports WHERE report_id=NEW.report_id AND revision=NEW.target_revision AND reviewed_by_admin_id=NEW.actor_admin_id)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing report action'; END IF;
  SET NEW.created_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_report_log AFTER UPDATE ON moderation_reports FOR EACH ROW
INSERT INTO moderation_audit_logs(actor_admin_id,action_type,report_id,target_revision,previous_state,new_state,reason)
VALUES(NEW.reviewed_by_admin_id,CASE NEW.status WHEN 'under_review' THEN 'report_review' WHEN 'resolved' THEN 'report_resolved' ELSE 'report_dismissed' END,
 NEW.report_id,NEW.revision,JSON_OBJECT('status',OLD.status,'reviewer',OLD.reviewed_by_admin_id),JSON_OBJECT('status',NEW.status,'reviewer',NEW.reviewed_by_admin_id),COALESCE(NEW.resolution_note,'بدء المراجعة'))$$
CREATE TRIGGER IF NOT EXISTS gh_keep_report BEFORE DELETE ON moderation_reports FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Keep report evidence'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_moderation_audit_logs_UPDATE BEFORE UPDATE ON moderation_audit_logs FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable moderation_audit_logs'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_moderation_audit_logs_DELETE BEFORE DELETE ON moderation_audit_logs FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable moderation_audit_logs'$$
DELIMITER ;
UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=15 AND applied_at IS NULL AND body_sha256=@migration_sha;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
