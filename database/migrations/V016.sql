SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_016()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=16 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=16 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>15 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(16,@migration_sha);
ALTER TABLE service_providers
  ADD moderation_revision INT UNSIGNED NOT NULL DEFAULT 0,
  ADD moderator_id BIGINT UNSIGNED,
  ADD moderation_reason VARCHAR(500),
  ADD FOREIGN KEY(moderator_id) REFERENCES users(user_id),
  ADD CHECK ((moderation_revision=0 AND moderator_id IS NULL AND moderation_reason IS NULL) OR
    (moderation_revision>0 AND moderator_id IS NOT NULL AND moderation_reason IS NOT NULL AND REGEXP_LIKE(moderation_reason,'[^[:space:]]')));
ALTER TABLE community_posts
  ADD moderation_revision INT UNSIGNED NOT NULL DEFAULT 0,
  ADD moderator_id BIGINT UNSIGNED,
  ADD moderation_reason VARCHAR(500),
  ADD FOREIGN KEY(moderator_id) REFERENCES users(user_id),
  ADD CHECK ((moderation_revision=0 AND moderator_id IS NULL AND moderation_reason IS NULL) OR
    (moderation_revision>0 AND moderator_id IS NOT NULL AND moderation_reason IS NOT NULL AND REGEXP_LIKE(moderation_reason,'[^[:space:]]')));
ALTER TABLE community_answers
  ADD moderation_revision INT UNSIGNED NOT NULL DEFAULT 0,
  ADD moderator_id BIGINT UNSIGNED,
  ADD moderation_reason VARCHAR(500),
  ADD FOREIGN KEY(moderator_id) REFERENCES users(user_id),
  ADD CHECK ((moderation_revision=0 AND moderator_id IS NULL AND moderation_reason IS NULL) OR
    (moderation_revision>0 AND moderator_id IS NOT NULL AND moderation_reason IS NOT NULL AND REGEXP_LIKE(moderation_reason,'[^[:space:]]')));
ALTER TABLE housing_listings
  ADD moderation_revision INT UNSIGNED NOT NULL DEFAULT 0,
  ADD moderator_id BIGINT UNSIGNED,
  ADD moderation_reason VARCHAR(500),
  ADD FOREIGN KEY(moderator_id) REFERENCES users(user_id),
  ADD CHECK ((moderation_revision=0 AND moderator_id IS NULL AND moderation_reason IS NULL) OR
    (moderation_revision>0 AND moderator_id IS NOT NULL AND moderation_reason IS NOT NULL AND REGEXP_LIKE(moderation_reason,'[^[:space:]]')));
ALTER TABLE provider_verification_history
  ADD moderation_revision INT UNSIGNED,
  ADD UNIQUE(provider_id,moderation_revision);
END$$
DELIMITER ;
CALL gh_apply_016();
DROP PROCEDURE gh_apply_016;
DELIMITER $$
CREATE TRIGGER IF NOT EXISTS gh_initial_service_providers BEFORE INSERT ON service_providers FOR EACH ROW
BEGIN
  IF NEW.moderation_revision<>0 OR NEW.verification_status<>'pending' OR NEW.criminal_record_verified<>0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Separate initial state from admin decision'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_guard_service_providers BEFORE UPDATE ON service_providers FOR EACH ROW
BEGIN
  IF OLD.verification_status<>NEW.verification_status OR OLD.criminal_record_verified<>NEW.criminal_record_verified THEN
    IF NEW.moderation_revision<>OLD.moderation_revision+1 OR NOT EXISTS(SELECT 1 FROM users WHERE user_id=NEW.moderator_id AND role='admin' AND status='active' FOR SHARE) OR NEW.verification_status='pending' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Active moderator and next revision required';
    END IF;
    SET NEW.verified_by_admin_id=NEW.moderator_id, NEW.verified_at=NOW(6);
  ELSEIF NEW.moderation_revision<>OLD.moderation_revision OR NOT (NEW.moderator_id<=>OLD.moderator_id)
    OR NOT (BINARY NEW.moderation_reason<=>BINARY OLD.moderation_reason) OR NOT (NEW.verified_by_admin_id<=>OLD.verified_by_admin_id) OR NOT (NEW.verified_at<=>OLD.verified_at) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Decision metadata is protected';
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_log_service_providers AFTER UPDATE ON service_providers FOR EACH ROW
BEGIN
  IF NEW.moderation_revision<>OLD.moderation_revision THEN
    INSERT INTO moderation_audit_logs(actor_admin_id,action_type,provider_id,target_revision,previous_state,new_state,reason)
    VALUES(NEW.moderator_id,'provider_verification',NEW.provider_id,NEW.moderation_revision,JSON_OBJECT('verification_status',OLD.verification_status,'criminal_record_verified',OLD.criminal_record_verified),JSON_OBJECT('verification_status',NEW.verification_status,'criminal_record_verified',NEW.criminal_record_verified),NEW.moderation_reason);
    IF NEW.verification_status<>OLD.verification_status THEN
      INSERT INTO provider_verification_history(provider_id,actor_admin_id,previous_status,new_status,reason,moderation_revision)
      VALUES(NEW.provider_id,NEW.moderator_id,OLD.verification_status,NEW.verification_status,NEW.moderation_reason,NEW.moderation_revision);
    END IF;
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_initial_community_posts BEFORE INSERT ON community_posts FOR EACH ROW
BEGIN
  IF NEW.moderation_revision<>0 OR NEW.status<>'active' OR NEW.is_pinned<>0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Separate initial state from admin decision'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_guard_community_posts BEFORE UPDATE ON community_posts FOR EACH ROW
BEGIN
  IF OLD.status<>NEW.status OR OLD.is_pinned<>NEW.is_pinned THEN
    IF NEW.moderation_revision<>OLD.moderation_revision+1 OR NOT EXISTS(SELECT 1 FROM users WHERE user_id=NEW.moderator_id AND role='admin' AND status='active' FOR SHARE) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Active moderator and next revision required';
    END IF;
  ELSEIF NEW.moderation_revision<>OLD.moderation_revision OR NOT (NEW.moderator_id<=>OLD.moderator_id)
    OR NOT (BINARY NEW.moderation_reason<=>BINARY OLD.moderation_reason) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Decision metadata is protected';
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_log_community_posts AFTER UPDATE ON community_posts FOR EACH ROW
BEGIN
  IF NEW.moderation_revision<>OLD.moderation_revision THEN
    INSERT INTO moderation_audit_logs(actor_admin_id,action_type,post_id,target_revision,previous_state,new_state,reason)
    VALUES(NEW.moderator_id,'post_moderation',NEW.post_id,NEW.moderation_revision,JSON_OBJECT('status',OLD.status,'is_pinned',OLD.is_pinned),JSON_OBJECT('status',NEW.status,'is_pinned',NEW.is_pinned),NEW.moderation_reason);
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_initial_community_answers BEFORE INSERT ON community_answers FOR EACH ROW
BEGIN
  IF NEW.moderation_revision<>0 OR NEW.status<>'active' OR NEW.is_verified_local_best<>0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Separate initial state from admin decision'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_guard_community_answers BEFORE UPDATE ON community_answers FOR EACH ROW
BEGIN
  IF OLD.status<>NEW.status OR OLD.is_verified_local_best<>NEW.is_verified_local_best THEN
    IF NEW.moderation_revision<>OLD.moderation_revision+1 OR NOT EXISTS(SELECT 1 FROM users WHERE user_id=NEW.moderator_id AND role='admin' AND status='active' FOR SHARE) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Active moderator and next revision required';
    END IF;
  ELSEIF NEW.moderation_revision<>OLD.moderation_revision OR NOT (NEW.moderator_id<=>OLD.moderator_id)
    OR NOT (BINARY NEW.moderation_reason<=>BINARY OLD.moderation_reason) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Decision metadata is protected';
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_log_community_answers AFTER UPDATE ON community_answers FOR EACH ROW
BEGIN
  IF NEW.moderation_revision<>OLD.moderation_revision THEN
    INSERT INTO moderation_audit_logs(actor_admin_id,action_type,answer_id,target_revision,previous_state,new_state,reason)
    VALUES(NEW.moderator_id,'answer_moderation',NEW.answer_id,NEW.moderation_revision,JSON_OBJECT('status',OLD.status,'is_verified_local_best',OLD.is_verified_local_best),JSON_OBJECT('status',NEW.status,'is_verified_local_best',NEW.is_verified_local_best),NEW.moderation_reason);
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_initial_housing_listings BEFORE INSERT ON housing_listings FOR EACH ROW
BEGIN
  IF NEW.moderation_revision<>0 OR NEW.status='hidden' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Separate initial state from admin decision'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_guard_housing_listings BEFORE UPDATE ON housing_listings FOR EACH ROW
BEGIN
  IF OLD.status<>NEW.status AND (NEW.status='hidden' OR OLD.status='hidden') THEN
    IF NEW.moderation_revision<>OLD.moderation_revision+1 OR NOT EXISTS(SELECT 1 FROM users WHERE user_id=NEW.moderator_id AND role='admin' AND status='active' FOR SHARE) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Active moderator and next revision required';
    END IF;
  ELSEIF NEW.moderation_revision<>OLD.moderation_revision OR NOT (NEW.moderator_id<=>OLD.moderator_id)
    OR NOT (BINARY NEW.moderation_reason<=>BINARY OLD.moderation_reason) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Decision metadata is protected';
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_log_housing_listings AFTER UPDATE ON housing_listings FOR EACH ROW
BEGIN
  IF NEW.moderation_revision<>OLD.moderation_revision THEN
    INSERT INTO moderation_audit_logs(actor_admin_id,action_type,housing_listing_id,target_revision,previous_state,new_state,reason)
    VALUES(NEW.moderator_id,'housing_moderation',NEW.listing_id,NEW.moderation_revision,JSON_OBJECT('status',OLD.status),JSON_OBJECT('status',NEW.status),NEW.moderation_reason);
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_target_revision BEFORE INSERT ON moderation_audit_logs FOR EACH ROW
BEGIN
  IF (NEW.provider_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM service_providers WHERE provider_id=NEW.provider_id AND moderator_id=NEW.actor_admin_id AND moderation_revision=NEW.target_revision))
    OR (NEW.post_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM community_posts WHERE post_id=NEW.post_id AND moderator_id=NEW.actor_admin_id AND moderation_revision=NEW.target_revision))
    OR (NEW.answer_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM community_answers WHERE answer_id=NEW.answer_id AND moderator_id=NEW.actor_admin_id AND moderation_revision=NEW.target_revision))
    OR (NEW.housing_listing_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM housing_listings WHERE listing_id=NEW.housing_listing_id AND moderator_id=NEW.actor_admin_id AND moderation_revision=NEW.target_revision))
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='No matching moderation decision'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_history_match BEFORE INSERT ON provider_verification_history FOR EACH ROW
BEGIN
  IF NEW.moderation_revision IS NULL OR NOT EXISTS(SELECT 1 FROM moderation_audit_logs WHERE provider_id=NEW.provider_id AND target_revision=NEW.moderation_revision
    AND actor_admin_id=NEW.actor_admin_id AND previous_state->>'$.verification_status'=NEW.previous_status AND new_state->>'$.verification_status'=NEW.new_status
    AND BINARY reason=BINARY NEW.reason) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='No corresponding verification audit'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_provider_verification_history_UPDATE BEFORE UPDATE ON provider_verification_history FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable provider_verification_history'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_provider_verification_history_DELETE BEFORE DELETE ON provider_verification_history FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable provider_verification_history'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_outbox_delivery_attempts_UPDATE BEFORE UPDATE ON outbox_delivery_attempts FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable outbox_delivery_attempts'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_outbox_delivery_attempts_DELETE BEFORE DELETE ON outbox_delivery_attempts FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable outbox_delivery_attempts'$$
DELIMITER ;
UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=16 AND applied_at IS NULL AND body_sha256=@migration_sha;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
