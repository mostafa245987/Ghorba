DELIMITER $$
CREATE PROCEDURE gh_verify_scheduling()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR EXISTS(SELECT 1 FROM service_bookings) OR
     NOT EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Only fresh synthetic Phase 3 fixtures';
  END IF;
  IF (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)<>10 OR NOT (@first <=> (SELECT GROUP_CONCAT(applied_at ORDER BY version_no) FROM schema_migrations)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Scheduling replay failed';
  END IF;
  START TRANSACTION;
  SET @start=NOW(6)+INTERVAL 1 DAY, @end=NOW(6)+INTERVAL 2 DAY;
  SET @p=ST_GeomFromText('POINT(31.25 30.05)',4326,'axis-order=long-lat');
  INSERT INTO users(user_id,full_name,phone_number,role,governorate_id,is_phone_verified,status)
    VALUES(4,'فني تجريبي','+201000000004','provider',1,1,'active');
  INSERT INTO service_providers(provider_id,user_id,category_id,governorate_id,neighborhood_id,location,bio_ar,inspection_fee)
    VALUES(2,4,1,1,1,@p,'فني',30);
  INSERT INTO provider_services(provider_service_id,provider_id,service_name_ar,indicative_price) VALUES(12,2,'صيانة',50);
  INSERT INTO user_addresses(address_id,user_id,governorate_id,neighborhood_id,label,street_details)
    VALUES(11,1,1,1,'سكن','شارع النيل'),(12,4,1,1,'سكن آخر','شارع النيل');
  INSERT INTO provider_slots(slot_id,provider_id,starts_at,ends_at,capacity,status) VALUES(11,1,@start,@end,1,'open');
  INSERT INTO provider_slots(slot_id,provider_id,starts_at,ends_at,capacity,status) VALUES(12,2,@start,@end,1,'open');
  INSERT INTO provider_slots(slot_id,provider_id,starts_at,ends_at,capacity,status) VALUES(13,1,@end,@end+INTERVAL 1 HOUR,2,'closed');
  INSERT INTO service_bookings SET booking_id=1,booking_code='MG-1',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  INSERT INTO booking_photos(booking_id,image_url) VALUES(1,'https://example.invalid/fixture');
  INSERT INTO booking_messages(booking_id,customer_id,technician_id,sender_user_id,body_text) VALUES(1,1,2,1,'أهلاً'),(1,1,2,2,'مرحباً');
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity) VALUES(1,@end,@end,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 1'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity) VALUES(1,@end+INTERVAL 2 HOUR,@end+INTERVAL 3 HOUR,0);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 2'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO provider_slots(provider_id,starts_at,ends_at,capacity) VALUES(1,@start+INTERVAL 5 MINUTE,@end+INTERVAL 1 HOUR,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 3'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE provider_slots SET capacity=3 WHERE slot_id=11;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 4'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=12,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 5'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=12,seat_no=1,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 6'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=12,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 7'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=4,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 8'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 9'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 10'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=2,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 11'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 12'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=13,seat_no=1,payment_method='cash',changed_by_user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 13'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1,status='completed';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 14'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    UPDATE service_bookings SET status='bogus' WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 15'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_bookings SET status='completed' WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 16'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET address_snapshot=JSON_OBJECT('x',1),status='confirmed' WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 17'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET inspection_fee_snapshot=1,status='confirmed' WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 18'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE slot_reservations SET status='released',released_at=NOW(6) WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 19'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 1 MINUTE);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 20'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO booking_tracking VALUES(1,@p,7,NOW(6));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 21'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO booking_messages(booking_id,customer_id,technician_id,sender_user_id,body_text) VALUES(1,1,2,3,'تجربة');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 22'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO booking_messages(booking_id,customer_id,technician_id,sender_user_id,body_text) VALUES(1,3,2,3,'تجربة');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 23'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO booking_photos(booking_id,image_url) VALUES(99,'test');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 24'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM booking_status_history WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 25'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE booking_status_history SET note_ar='تغيير' WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 26'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO booking_status_history(booking_id,version,from_status,to_status,changed_by_user_id) VALUES(1,2,'pending','confirmed',2);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 27'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_bookings SET status='confirmed',changed_by_user_id=3 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 28'; END IF;
  IF (SELECT COUNT(*) FROM service_bookings)<>1 OR (SELECT COUNT(*) FROM booking_status_history)<>1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Failed insert or transition leaked data';
  END IF;
  UPDATE service_bookings SET status='confirmed',changed_by_user_id=2 WHERE booking_id=1;
  UPDATE service_bookings SET status='en_route' WHERE booking_id=1;
  INSERT INTO booking_tracking(booking_id,technician_location,eta_minutes) VALUES(1,@p,10);
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='inspecting' WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 29'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)-INTERVAL 1 SECOND);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 30'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 16 MINUTE);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 31'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,'bad',1,NOW(6)+INTERVAL 1 MINUTE);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 32'; END IF;
  INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 10 MINUTE);
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 10 MINUTE);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 33'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE booking_pins SET attempts=6 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 34'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE booking_pins SET consumed_at=expires_at WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 35'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3617 SET caught=TRUE;
    UPDATE booking_tracking SET technician_location=ST_GeomFromText('POINT(31 93)',4326,'axis-order=long-lat') WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 36'; END IF;
  UPDATE booking_pins SET attempts=5 WHERE booking_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE booking_pins SET consumed_at=NOW(6) WHERE open_guard=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 37'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE booking_pins SET attempts=0 WHERE open_guard=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 38'; END IF;
  UPDATE booking_pins SET invalidated_at=NOW(6) WHERE booking_id=1;
  INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('z',32),1,NOW(6)+INTERVAL 10 MINUTE);
  SAVEPOINT before_arrival;
  UPDATE booking_pins SET consumed_at=NOW(6) WHERE booking_id=1 AND open_guard=1;
  UPDATE service_bookings SET status='inspecting' WHERE booking_id=1;
  ROLLBACK TO before_arrival;
  IF NOT EXISTS(SELECT 1 FROM booking_pins WHERE open_guard=1) OR NOT EXISTS(SELECT 1 FROM booking_tracking WHERE booking_id=1)
    OR EXISTS(SELECT 1 FROM booking_status_history WHERE to_status='inspecting') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Arrival rollback failure';
  END IF;
  UPDATE booking_pins SET consumed_at=NOW(6) WHERE booking_id=1 AND open_guard=1;
  UPDATE service_bookings SET status='inspecting' WHERE booking_id=1;
  UPDATE service_bookings SET status='in_progress' WHERE booking_id=1;
  UPDATE service_bookings SET status='completed' WHERE booking_id=1;
  UPDATE provider_slots SET status='open' WHERE slot_id=13;
  SAVEPOINT attempt_booking;
  INSERT INTO service_bookings SET booking_id=3,booking_code='MG-3',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req3',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=13,seat_no=1,payment_method='cash',changed_by_user_id=1;
  ROLLBACK TO attempt_booking;
  INSERT INTO service_bookings SET booking_id=3,booking_code='MG-3',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req3',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=13,seat_no=1,payment_method='cash',changed_by_user_id=1;
  UPDATE service_bookings SET status='cancelled' WHERE booking_id=3;
  INSERT INTO service_bookings SET booking_id=4,booking_code='MG-4',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req4',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=13,seat_no=1,payment_method='cash',changed_by_user_id=1;
  INSERT INTO service_bookings SET booking_id=5,booking_code='MG-5',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req5',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=13,seat_no=2,payment_method='cash',changed_by_user_id=1;
  INSERT INTO service_bookings SET booking_id=6,booking_code='MG-6',user_id=4,provider_id=1,technician_id=2,provider_service_id=1,address_id=12,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=4;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE booking_pins SET consumed_at=NULL WHERE consumed_at IS NOT NULL;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 39'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='confirmed' WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 40'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE service_bookings SET status='pending' WHERE booking_id=3;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 41'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM slot_reservations WHERE booking_id=3;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 42'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM service_bookings WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected scheduling rejection 43'; END IF;
  UPDATE user_addresses SET street_details='عنوان جديد' WHERE address_id=11;
  IF NOT EXISTS(SELECT 1 FROM service_bookings WHERE booking_id=1 AND completed_at IS NOT NULL AND version=6 AND address_snapshot->>'$.street'='شارع النيل')
    OR EXISTS(SELECT 1 FROM booking_tracking) OR (SELECT COUNT(*) FROM booking_status_history WHERE booking_id=1)<>6
    OR NOT EXISTS(SELECT 1 FROM slot_reservations WHERE booking_id=1 AND status='consumed')
    OR NOT EXISTS(SELECT 1 FROM slot_reservations WHERE booking_id=3 AND status='released')
    OR NOT EXISTS(SELECT 1 FROM provider_slot_counts WHERE slot_id=13 AND reserved_count=2)
    OR EXISTS(SELECT 1 FROM slot_reservations WHERE booking_id=6) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Booking completion, snapshot, tracking or capacity failure';
  END IF;
  ROLLBACK;
  IF EXISTS(SELECT 1 FROM service_bookings) OR EXISTS(SELECT 1 FROM provider_slots) OR EXISTS(SELECT 1 FROM booking_status_history) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Scheduling rollback failure';
  END IF;
END$$
DELIMITER ;
CALL gh_verify_scheduling();
DROP PROCEDURE gh_verify_scheduling;
DELIMITER $$
CREATE PROCEDURE gh_clock_prepare()
BEGIN
  SET @clock=UNIX_TIMESTAMP();
  SET @start=NOW(6)+INTERVAL 1 DAY, @end=NOW(6)+INTERVAL 2 DAY;
  START TRANSACTION;
  INSERT INTO user_addresses(address_id,user_id,governorate_id,neighborhood_id,label,street_details)
    VALUES(11,1,1,1,'سكن','شارع النيل');
  INSERT INTO provider_slots(slot_id,provider_id,starts_at,ends_at,capacity) VALUES(11,1,@start,@end,2);
  INSERT INTO service_bookings SET booking_id=1,booking_code='MG-1',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=1,payment_method='cash',changed_by_user_id=1;
  INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='scheduled',slot_id=11,seat_no=2,payment_method='cash',changed_by_user_id=1;
  UPDATE service_bookings SET status='confirmed',changed_by_user_id=2 WHERE booking_id=1;
  UPDATE service_bookings SET status='en_route' WHERE booking_id=1;
  INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(1,REPEAT('y',32),1,NOW(6)+INTERVAL 10 MINUTE);
END$$
CREATE PROCEDURE gh_clock_verify()
BEGIN
  DECLARE expired_pin BOOLEAN DEFAULT FALSE;
  DECLARE expired_hold BOOLEAN DEFAULT FALSE;
  IF NOW()<FROM_UNIXTIME(@clock+960) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Test clock not advanced'; END IF;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET expired_pin=TRUE;
    UPDATE booking_pins SET consumed_at=NOW(6) WHERE booking_id=1;
  END;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET expired_hold=TRUE;
    UPDATE service_bookings SET status='confirmed',changed_by_user_id=2 WHERE booking_id=2;
  END;
  IF NOT expired_pin OR NOT expired_hold THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expiry guard failed'; END IF;
  UPDATE service_bookings SET status='cancelled' WHERE booking_id=2;
  IF NOT EXISTS(SELECT 1 FROM slot_reservations WHERE booking_id=2 AND status='expired' AND live_seat IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expired hold did not clear';
  END IF;
  ROLLBACK;
END$$
DELIMITER ;
CALL gh_clock_prepare();
SET SESSION timestamp=@clock+960;
CALL gh_clock_verify();
SET SESSION timestamp=DEFAULT;
DROP PROCEDURE gh_clock_prepare;
DROP PROCEDURE gh_clock_verify;
