DELIMITER $$
CREATE PROCEDURE gh_test_guard()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR EXISTS(SELECT 1 FROM service_bookings) OR
    NOT EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Synthetic fixture required'; END IF;
  START TRANSACTION;
  INSERT INTO user_addresses(address_id,user_id,governorate_id,neighborhood_id,label,street_details) VALUES(11,1,1,1,'سكن','شارع النيل');
  UPDATE service_providers SET verification_status='suspended',availability_status='offline' WHERE provider_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=1,booking_code='MG-1',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  UPDATE service_providers SET verification_status='approved',availability_status='available' WHERE provider_id=1;
  UPDATE users SET status='disabled' WHERE user_id=2;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=1,booking_code='MG-1',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  UPDATE users SET status='active' WHERE user_id=2;
  UPDATE provider_services SET is_active=0 WHERE provider_service_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=1,booking_code='MG-1',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  UPDATE provider_services SET is_active=1 WHERE provider_service_id=1;
  IF EXISTS(SELECT 1 FROM service_bookings) OR EXISTS(SELECT 1 FROM booking_status_history) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rejected booking leaked'; END IF;
  INSERT INTO provider_slots(slot_id,provider_id,starts_at,ends_at) VALUES(11,1,NOW(6)+INTERVAL 1 DAY,NOW(6)+INTERVAL 2 DAY);
  INSERT INTO service_bookings SET booking_id=1,booking_code='MG-1',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='confirmed',changed_by_user_id=1 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE service_bookings'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='cancelled',changed_by_user_id=3 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE service_bookings'; END IF;
  IF (SELECT COUNT(*) FROM booking_status_history)<>1 OR NOT EXISTS(SELECT 1 FROM slot_reservations WHERE status='held') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rejected transition leaked'; END IF;
  UPDATE service_bookings SET status='confirmed',changed_by_user_id=2 WHERE booking_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='en_route',changed_by_user_id=1 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE service_bookings'; END IF;
  UPDATE service_bookings SET status='en_route',changed_by_user_id=2 WHERE booking_id=1;
  INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 10 MINUTE);
  UPDATE booking_pins SET consumed_at=NOW(6) WHERE booking_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='inspecting',changed_by_user_id=1 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE service_bookings'; END IF;
  UPDATE service_bookings SET status='inspecting',changed_by_user_id=2 WHERE booking_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='in_progress',changed_by_user_id=1 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE service_bookings'; END IF;
  UPDATE service_bookings SET status='in_progress',changed_by_user_id=2 WHERE booking_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='completed',changed_by_user_id=1 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE service_bookings'; END IF;
  UPDATE service_bookings SET status='completed',changed_by_user_id=2 WHERE booking_id=1;
  INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  UPDATE service_bookings SET status='cancelled',changed_by_user_id=1 WHERE booking_id=2;
  INSERT INTO service_bookings SET booking_id=3,booking_code='MG-3',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req3',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  UPDATE service_bookings SET status='confirmed',changed_by_user_id=2 WHERE booking_id=3;
  UPDATE service_bookings SET status='cancelled',changed_by_user_id=2 WHERE booking_id=3;
  IF (SELECT COUNT(*) FROM service_bookings WHERE status='cancelled')<>2 OR
    NOT EXISTS(SELECT 1 FROM service_providers WHERE provider_id=1 AND completed_jobs_count=3) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Guard positive path failed'; END IF;
  ROLLBACK;
  IF EXISTS(SELECT 1 FROM service_bookings) OR NOT EXISTS(SELECT 1 FROM service_providers WHERE provider_id=1 AND completed_jobs_count=2) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Guard rollback failed'; END IF;
END$$
DELIMITER ;
CALL gh_test_guard();
DROP PROCEDURE gh_test_guard;
