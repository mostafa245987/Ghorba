DELIMITER $$
CREATE PROCEDURE gh_test_moderation()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR EXISTS(SELECT 1 FROM moderation_reports) OR
     NOT EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Synthetic fixtures required'; END IF;
  IF (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)<>17 OR NOT (@first <=> (SELECT GROUP_CONCAT(applied_at ORDER BY version_no) FROM schema_migrations)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 7 replay failed'; END IF;
  IF (SELECT COUNT(*) FROM service_categories WHERE slug IN ('technicians','restaurants','hospitals','pharmacies','supermarket'))<>5 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Reference rows missing'; END IF;
  START TRANSACTION;
  INSERT INTO user_addresses(address_id,user_id,governorate_id,neighborhood_id,label,street_details) VALUES(11,1,1,1,'سكن','شارع النيل');
  INSERT INTO service_bookings SET booking_id=1,booking_code='MG-1',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',report_id=1,provider_id=1;
  INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',report_id=2,place_id=1;
  INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',report_id=3,post_id=1;
  INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',report_id=4,answer_id=1;
  INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',report_id=5,booking_id=1;
  INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',report_id=6,housing_listing_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 1'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',post_id=1,place_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 2'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',provider_id=999;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 3'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',place_id=999;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 4'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',post_id=999;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 5'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',answer_id=999;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 6'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',booking_id=999;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 7'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',housing_listing_id=999;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 8'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=99,category='اختبار',description='بلاغ',post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 9'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=3,category='اختبار',description='بلاغ',booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 10'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='بلاغ',place_id=1,status='resolved';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 11'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO moderation_reports SET reporter_user_id=1,category='اختبار',description='   ',post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 12'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE moderation_reports SET status='under_review',reviewed_by_admin_id=2 WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 13'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE moderation_reports SET status='resolved',reviewed_by_admin_id=3 WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 14'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE moderation_reports SET post_id=1,status='under_review',reviewed_by_admin_id=3 WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 15'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM moderation_reports WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 16'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_providers SET verification_status='suspended',availability_status='offline' WHERE provider_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 17'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_providers SET verified_at=NULL WHERE provider_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 18'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE community_posts SET is_pinned=1 WHERE post_id=4;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 19'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE community_answers SET is_verified_local_best=0 WHERE answer_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 20'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE housing_listings SET status='hidden' WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 21'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO provider_verification_history(provider_id,actor_admin_id,previous_status,new_status,reason) VALUES(1,3,'approved','suspended','زائف');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 22'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM provider_verification_history WHERE provider_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 23'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE community_posts SET is_pinned=1,moderator_id=2,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE post_id=4;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 24'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE community_posts SET is_pinned=1,moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='  ' WHERE post_id=4;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 25'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO moderation_audit_logs(actor_admin_id,post_id,target_revision,action_type,reason,previous_state,new_state) VALUES(3,4,1,'post_moderation','تجربة',JSON_OBJECT(),JSON_OBJECT('x',1));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 26'; END IF;
  UPDATE users SET status='disabled' WHERE user_id=3;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE moderation_reports SET status='under_review',reviewed_by_admin_id=3 WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 27'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE community_posts SET is_pinned=1,moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE post_id=4;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 28'; END IF;
  UPDATE users SET status='active' WHERE user_id=3;
  IF (SELECT COUNT(*) FROM moderation_reports)<>6 OR EXISTS(SELECT 1 FROM moderation_audit_logs) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Failed report writes leaked'; END IF;
  UPDATE moderation_reports SET status='under_review',reviewed_by_admin_id=3 WHERE report_id=6;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE moderation_reports SET status='resolved',resolution_note=' ' WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 29'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE moderation_reports SET status='dismissed',resolution_note='قرار',reviewed_by_admin_id=1 WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 30'; END IF;
  SAVEPOINT housing_decision;
  UPDATE housing_listings SET status='hidden',moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE listing_id=1;
  UPDATE moderation_reports SET status='resolved',resolution_note='إخفاء الإعلان' WHERE report_id=6;
  IF EXISTS(SELECT 1 FROM public_housing WHERE listing_id=1) OR NOT EXISTS(SELECT 1 FROM saved_housing_listings WHERE listing_id=1) OR
     (SELECT COUNT(*) FROM moderation_audit_logs)<>3 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Housing resolution failed'; END IF;
  ROLLBACK TO housing_decision;
  IF NOT EXISTS(SELECT 1 FROM public_housing WHERE listing_id=1) OR (SELECT COUNT(*) FROM moderation_audit_logs)<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Decision rollback failed'; END IF;
  UPDATE housing_listings SET status='hidden',moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE listing_id=1;
  UPDATE moderation_reports SET status='resolved',resolution_note='إخفاء الإعلان' WHERE report_id=6;
  UPDATE moderation_reports SET status='under_review',reviewed_by_admin_id=3 WHERE report_id=2;
  UPDATE moderation_reports SET status='dismissed',resolution_note='لم تثبت المخالفة' WHERE report_id=2;
  UPDATE community_posts SET is_pinned=1,moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE post_id=4;
  UPDATE community_posts SET status='hidden',is_pinned=0,moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE post_id=4;
  UPDATE community_answers SET is_verified_local_best=0,moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE answer_id=1;
  UPDATE community_answers SET status='active',is_verified_local_best=1,moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE answer_id=6;
  UPDATE service_providers SET verification_status='suspended',availability_status='offline',moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE provider_id=1;
  UPDATE service_providers SET verification_status='approved',moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='اختبار إشراف' WHERE provider_id=1;
  IF (SELECT COUNT(*) FROM moderation_audit_logs)<>11 OR (SELECT COUNT(*) FROM provider_verification_history WHERE moderation_revision IS NOT NULL)<>2
    OR NOT EXISTS(SELECT 1 FROM moderation_audit_logs WHERE provider_id=1 AND previous_state->>'$.verification_status'='suspended' AND new_state->>'$.verification_status'='approved')
    OR NOT EXISTS(SELECT 1 FROM moderation_reports WHERE report_id=6 AND resolved_at>=reviewed_at AND revision=2)
    OR EXISTS(SELECT 1 FROM visible_community_posts WHERE post_id=4)
    OR NOT EXISTS(SELECT 1 FROM visible_community_answers WHERE answer_id=6 AND is_verified_local_best=1)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Audit trail mismatch'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE moderation_reports SET status='under_review',reviewed_by_admin_id=3 WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 31'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE moderation_audit_logs SET reason='تعديل' WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 32'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM moderation_audit_logs WHERE report_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 33'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE provider_verification_history SET reason='تعديل' WHERE provider_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 34'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1451 SET caught=TRUE;
    DELETE FROM housing_listings WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected moderation rejection 35'; END IF;
  SAVEPOINT alternative_decision;
  UPDATE service_providers SET verification_status='rejected',availability_status='offline',moderator_id=3,moderation_revision=moderation_revision+1,moderation_reason='رفض تجريبي' WHERE provider_id=1;
  IF NOT EXISTS(SELECT 1 FROM provider_verification_history WHERE new_status='rejected' AND moderation_revision=3) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection history'; END IF;
  ROLLBACK TO alternative_decision;
  UPDATE users SET status='disabled' WHERE user_id=3;
  IF (SELECT COUNT(*) FROM moderation_audit_logs WHERE actor_admin_id=3)<>11 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Historical moderator lost'; END IF;
  UPDATE users SET status='active' WHERE user_id=3;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE moderation_reports SET reviewed_by_admin_id=3,status='under_review',resolution_note='مبكر' WHERE report_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE moderation_reports'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE community_posts SET status='active',moderator_id=3,moderation_revision=2,moderation_reason='قديم' WHERE post_id=4;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE community_posts'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE community_posts SET moderation_reason='تغيير' WHERE post_id=4;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE community_posts'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO community_posts(user_id,governorate_id,neighborhood_id,topic_tag,title_ar,body_ar,is_pinned) VALUES(1,1,1,'موضوع','تجربة','تجربة',1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO moderation_audit_logs(actor_admin_id,action_type,target_revision,reason,previous_state,new_state) VALUES(3,'provider_verification',1,'اختبار',JSON_OBJECT(),JSON_OBJECT('a',1));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO moderation_audit_logs(actor_admin_id,action_type,report_id,target_revision,reason,previous_state,new_state) VALUES(3,'post_moderation',6,2,'اختبار',JSON_OBJECT(),JSON_OBJECT('a',1));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  INSERT INTO outbox_events(event_id,event_key,event_type,aggregate_type,aggregate_id,payload) VALUES(78,'phase7','test','synthetic','1',JSON_OBJECT());
  INSERT INTO outbox_delivery_attempts(event_id,attempt_number,result) VALUES(78,1,'retry');
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE outbox_delivery_attempts SET result='success' WHERE event_id=78;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE outbox_delivery_attempts'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM outbox_delivery_attempts WHERE event_id=78;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: DELETE FROM'; END IF;
  ROLLBACK;
  IF EXISTS(SELECT 1 FROM moderation_reports) OR EXISTS(SELECT 1 FROM moderation_audit_logs) OR EXISTS(SELECT 1 FROM provider_verification_history WHERE moderation_revision IS NOT NULL)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Moderation rollback failed'; END IF;
END$$
DELIMITER ;
CALL gh_test_moderation();
DROP PROCEDURE gh_test_moderation;
