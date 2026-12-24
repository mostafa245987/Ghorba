DELIMITER $$
CREATE PROCEDURE gh_finish_job(IN job BIGINT UNSIGNED)
BEGIN
  UPDATE service_bookings SET status='confirmed',changed_by_user_id=2 WHERE booking_id=job;
  UPDATE service_bookings SET status='en_route' WHERE booking_id=job;
  INSERT INTO booking_pins(booking_id,verification_pin_hash,key_version,expires_at) VALUES(job,REPEAT('z',32),1,NOW(6)+INTERVAL 10 MINUTE);
  UPDATE booking_pins SET consumed_at=NOW(6) WHERE booking_id=job;
  UPDATE service_bookings SET status='inspecting' WHERE booking_id=job;
  UPDATE service_bookings SET status='completed' WHERE booking_id=job;
END$$
CREATE PROCEDURE gh_test_bills()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR EXISTS(SELECT 1 FROM service_bookings) OR
    NOT EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Synthetic fixture required'; END IF;
  IF (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)<>12 OR NOT (@first <=> (SELECT GROUP_CONCAT(applied_at ORDER BY version_no) FROM schema_migrations)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 5 rerun changed metadata';
  END IF;
  START TRANSACTION;
  INSERT INTO user_addresses(address_id,user_id,governorate_id,neighborhood_id,label,street_details) VALUES(11,1,1,1,'سكن','شارع النيل');
  INSERT INTO service_bookings SET booking_id=1,booking_code='MG-1',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req1',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  INSERT INTO service_bookings SET booking_id=2,booking_code='MG-2',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req2',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  INSERT INTO service_bookings SET booking_id=3,booking_code='MG-3',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req3',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='instapay',changed_by_user_id=1;
  INSERT INTO service_bookings SET booking_id=4,booking_code='MG-4',user_id=1,provider_id=1,technician_id=2,provider_service_id=1,address_id=11,idempotency_key='req4',request_hash=REPEAT('x',32),address_snapshot=JSON_OBJECT('street','شارع النيل'),service_snapshot=JSON_OBJECT('title','سباكة'),inspection_fee_snapshot=50.25,issue_tags=JSON_ARRAY('تسريب'),problem_description='تسريب مياه',urgency_type='emergency',payment_method='cash',changed_by_user_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO invoices(invoice_id,invoice_number,booking_id,user_id,provider_id) VALUES(1,'INV1',1,1,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(1,1,1,5,JSON_ARRAY('دقيق'));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  CALL gh_finish_job(1);
  CALL gh_finish_job(2);
  CALL gh_finish_job(3);
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO invoices(invoice_id,invoice_number,booking_id,user_id,provider_id) VALUES(1,'INV1',1,3,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO invoices(invoice_id,invoice_number,booking_id,user_id,provider_id) VALUES(1,'INV1',1,1,99);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  INSERT INTO invoices(invoice_id,invoice_number,booking_id,user_id,provider_id) VALUES(1,'INV1',1,1,1);
  INSERT INTO invoices(invoice_id,invoice_number,booking_id,user_id,provider_id) VALUES(2,'INV2',2,1,1);
  INSERT INTO invoices(invoice_id,invoice_number,booking_id,user_id,provider_id) VALUES(3,'INV3',3,1,1);
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO invoices(invoice_id,invoice_number,booking_id,user_id,provider_id) VALUES(5,'INV5',1,1,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE invoices SET issued_at=NOW(6) WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE invoices'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price) VALUES(1,'inspection','كشف',1,-1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price) VALUES(1,'inspection','كشف',0,50.25);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price) VALUES(1,'inspection','كشف',1,40.00);
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE invoices SET issued_at=NOW(6) WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE invoices'; END IF;
  UPDATE invoice_line_items SET unit_price=50.25 WHERE invoice_id=1;
  INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price) VALUES(2,'inspection','كشف',1,50.25);
  INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price) VALUES(3,'inspection','كشف',1,50.25);
  INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price) VALUES
    (1,'labor','عمل',3,10.01),(1,'parts','قطع',2.50,1.11),(1,'platform_fee','رسوم',1,3);
  INSERT INTO promotions VALUES
    (1,'first','first_booking',5,NOW(6)-INTERVAL 1 DAY,NOW(6)+INTERVAL 1 DAY,1),
    (2,'full','once_per_user',50.25,NOW(6)-INTERVAL 1 DAY,NOW(6)+INTERVAL 1 DAY,1),
    (3,'off','once_per_user',10,NOW(6)-INTERVAL 1 DAY,NOW(6)+INTERVAL 1 DAY,0);
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE invoices SET issued_at=NOW(6),promotion_id=1 WHERE invoice_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE invoices'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE invoices SET issued_at=NOW(6),promotion_id=3 WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE invoices'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE invoices SET issued_at=NOW(6),promotion_id=1,provider_discount=6 WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE invoices'; END IF;
  UPDATE invoices SET issued_at=NOW(6),promotion_id=1,provider_discount=2 WHERE invoice_id=1;
  UPDATE invoices SET issued_at=NOW(6),promotion_id=2,provider_discount=50.25 WHERE invoice_id=2;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    UPDATE invoices SET issued_at=NOW(6),promotion_id=2 WHERE invoice_id=3;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE invoices'; END IF;
  IF EXISTS(SELECT 1 FROM invoices WHERE invoice_id=3 AND issued_at IS NOT NULL) OR (SELECT COUNT(*) FROM promotion_redemptions)<>2 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Failed redemption leaked';
  END IF;
  UPDATE invoices SET issued_at=NOW(6) WHERE invoice_id=3;
  UPDATE users SET full_name='اسم جديد' WHERE user_id=1;
  IF NOT EXISTS(SELECT 1 FROM invoices WHERE invoice_id=1 AND total_amount=81.06 AND parts_amount=2.78 AND labor_amount=30.03 AND
    platform_discount=3 AND customer_snapshot->>'$.name'='مستخدم تجريبي') OR NOT EXISTS(SELECT 1 FROM invoices WHERE invoice_id=2 AND total_amount=0)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Amount or snapshot incorrect'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE invoices SET customer_snapshot=JSON_OBJECT() WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE invoices'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM invoices WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: DELETE FROM'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO invoice_line_items(invoice_id,line_type,description_ar,quantity,unit_price) VALUES(1,'inspection','كشف',1,50.25);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM invoice_line_items WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: DELETE FROM'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE invoice_line_items SET quantity=2 WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE invoice_line_items'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM promotion_redemptions WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: DELETE FROM'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(1,3,1,5,JSON_ARRAY('دقيق'));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(1,1,99,5,JSON_ARRAY('دقيق'));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(1,1,1,0,JSON_ARRAY('دقيق'));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(1,1,1,6,JSON_ARRAY('دقيق'));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SAVEPOINT before_review;
  INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(1,1,1,5,JSON_ARRAY('دقيق'));
  ROLLBACK TO before_review;
  IF NOT EXISTS(SELECT 1 FROM service_providers WHERE provider_id=1 AND completed_jobs_count=5 AND rating_sum=9 AND reviews_count=2)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Review rollback failed'; END IF;
  INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(1,1,1,5,JSON_ARRAY('دقيق'));
  INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(2,1,1,1,JSON_ARRAY('دقيق'));
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO provider_reviews(booking_id,user_id,provider_id,rating,review_tags) VALUES(1,1,1,5,JSON_ARRAY('دقيق'));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE provider_reviews SET rating=3 WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE provider_reviews'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM provider_reviews WHERE booking_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: DELETE FROM'; END IF;
  IF NOT EXISTS(SELECT 1 FROM service_providers WHERE provider_id=1 AND completed_jobs_count=5 AND rating_sum=15 AND reviews_count=4 AND avg_rating=3.75)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Review aggregates failed'; END IF;
END$$
CREATE PROCEDURE gh_test_ledger()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  DECLARE conflict_msg TEXT;
  INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(1,1,1,'settle','cash',81.06,NULL,'key1',REPEAT('h',32),'sim1','declined');
  IF EXISTS(SELECT 1 FROM provider_earnings_ledger) OR EXISTS(SELECT 1 FROM warranties) OR EXISTS(SELECT 1 FROM invoice_balances WHERE payment_status<>'unpaid') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Decline created settlement'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(2,1,2,'settle','cash',81.06,NULL,'key2',REPEAT('h',32),'sim2','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(2,1,1,'settle','instapay',81.06,NULL,'key2',REPEAT('h',32),'sim2','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(2,1,1,'settle','cash',80,NULL,'key2',REPEAT('h',32),'sim2','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(2,2,1,'settle','cash',0,NULL,'key2',REPEAT('h',32),'sim2','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(2,2,1,'zero_settlement','cash',0,NULL,'key2',REPEAT('h',32),'sim2','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(2,1,1,'zero_settlement','none',0,NULL,'key2',REPEAT('h',32),'sim2','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SAVEPOINT before_charge;
  INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(2,1,1,'settle','cash',81.06,NULL,'key2',REPEAT('h',32),'sim2','succeeded');
  ROLLBACK TO before_charge;
  IF EXISTS(SELECT 1 FROM warranties) OR EXISTS(SELECT 1 FROM provider_earnings_ledger) OR (SELECT COUNT(*) FROM payment_transactions)<>1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Settlement rollback failed'; END IF;
  INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(2,1,1,'settle','cash',81.06,NULL,'key2',REPEAT('h',32),'sim2','succeeded');
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 GET DIAGNOSTICS CONDITION 1 conflict_msg=MESSAGE_TEXT;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(3,1,1,'settle','cash',81.06,NULL,'key2',REPEAT('x',32),'sim3','succeeded');
  END;
  IF NOT (conflict_msg<=>'Conflicting payment retry') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Mismatch not detected'; END IF;
  SET conflict_msg=NULL;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 GET DIAGNOSTICS CONDITION 1 conflict_msg=MESSAGE_TEXT;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(3,1,1,'settle','cash',81.05,NULL,'key2',REPEAT('h',32),'sim3','succeeded');
  END;
  IF NOT (conflict_msg<=>'Conflicting payment retry') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Changed amount not detected'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(3,1,1,'settle','cash',81.06,NULL,'key2',REPEAT('h',32),'sim3','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(3,1,1,'settle','cash',81.06,NULL,'key3',REPEAT('h',32),'sim3','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE payment_transactions SET amount=1 WHERE transaction_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE payment_transactions'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    DELETE FROM payment_transactions WHERE transaction_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: DELETE FROM'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO provider_earnings_ledger VALUES(1,1,1,12,NOW(6));
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE provider_earnings_ledger SET signed_amount=0 WHERE transaction_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE provider_earnings_ledger'; END IF;
  INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(3,2,1,'zero_settlement','none',0,NULL,'key3',REPEAT('h',32),'sim3','succeeded');
  INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(4,3,1,'settle','instapay',50.25,NULL,'key4',REPEAT('h',32),'sim4','succeeded');
  IF (SELECT COUNT(*) FROM invoice_balances WHERE payment_status='paid')<>3 OR
    (SELECT COUNT(*) FROM warranty_state WHERE expires_at=starts_at+INTERVAL 14 DAY AND status='active')<>3 OR
    NOT EXISTS(SELECT 1 FROM provider_earnings_ledger WHERE transaction_id=2 AND signed_amount=81.06) OR
    NOT EXISTS(SELECT 1 FROM provider_earnings_ledger WHERE transaction_id=3 AND signed_amount=0)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Warranty or allocation failure'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE warranties SET duration_days=10,claimed_at=NOW(6) WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE warranties'; END IF;
  UPDATE warranties SET claimed_at=NOW(6) WHERE invoice_id=2;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE warranties SET claimed_at=NULL WHERE invoice_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE warranties'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO payment_disputes(invoice_id,opened_by_user_id,reason) VALUES(1,2,'اختبار');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  INSERT INTO payment_disputes(invoice_id,opened_by_user_id,reason) VALUES(1,1,'اختبار');
  IF NOT EXISTS(SELECT 1 FROM invoice_balances WHERE invoice_id=1 AND payment_status='disputed') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dispute invisible'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(5,1,3,'refund','cash',81.06,2,'key5',REPEAT('h',32),'sim5','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE payment_disputes SET status='resolved',resolved_by_admin_id=2,resolution='تم' WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE payment_disputes'; END IF;
  UPDATE payment_disputes SET status='resolved',resolved_by_admin_id=3,resolution='تم' WHERE invoice_id=1;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(5,1,3,'refund','cash',80.00,2,'key5',REPEAT('h',32),'sim5','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(5,1,3,'refund','cash',83.00,2,'key5',REPEAT('h',32),'sim5','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(5,1,3,'refund','cash',81.06,4,'key5',REPEAT('h',32),'sim5','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(5,1,1,'refund','cash',81.06,2,'key5',REPEAT('h',32),'sim5','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(5,2,3,'refund','none',0,3,'key5',REPEAT('h',32),'sim5','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(5,1,3,'refund','cash',81.06,2,'key5',REPEAT('h',32),'sim5','succeeded');
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO payment_transactions(transaction_id,invoice_id,actor_user_id,operation,method,amount,original_transaction_id,idempotency_key,request_hash,simulation_reference,result) VALUES(6,1,3,'refund','cash',81.06,2,'key6',REPEAT('h',32),'sim6','succeeded');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: INSERT INTO'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE warranties SET claimed_at=NOW(6) WHERE invoice_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE warranties'; END IF;
  IF (SELECT COUNT(*) FROM payment_transactions)<>5 OR (SELECT COUNT(*) FROM provider_earnings_ledger)<>4
    OR (SELECT SUM(signed_amount) FROM provider_earnings_ledger WHERE invoice_id=1)<>0
    OR NOT EXISTS(SELECT 1 FROM invoice_balances WHERE invoice_id=1 AND payment_status='refunded')
    OR NOT EXISTS(SELECT 1 FROM warranty_state WHERE invoice_id=1 AND status='voided')
    OR NOT EXISTS(SELECT 1 FROM warranty_state WHERE invoice_id=2 AND status='claimed')
    OR (SELECT COUNT(*) FROM promotion_redemptions)<>2 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Refund reconciliation failed'; END IF;
END$$
CREATE PROCEDURE gh_test_expiry()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF NOT EXISTS(SELECT 1 FROM warranty_state WHERE invoice_id=3 AND status='expired') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Warranty did not expire'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1644 SET caught=TRUE;
    UPDATE warranties SET claimed_at=NOW(6) WHERE invoice_id=3;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing rejection: UPDATE warranties'; END IF;
  ROLLBACK;
  IF EXISTS(SELECT 1 FROM invoices) OR EXISTS(SELECT 1 FROM payment_transactions) OR EXISTS(SELECT 1 FROM provider_reviews)
    OR NOT EXISTS(SELECT 1 FROM service_providers WHERE provider_id=1 AND reviews_count=2 AND rating_sum=9 AND completed_jobs_count=2)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 5 rollback failed'; END IF;
END$$
DELIMITER ;
CALL gh_test_bills();
CALL gh_test_ledger();
SET @later=UNIX_TIMESTAMP()+15*86400;
SET SESSION timestamp=@later;
CALL gh_test_expiry();
SET SESSION timestamp=DEFAULT;
DROP PROCEDURE gh_test_expiry;
DROP PROCEDURE gh_test_ledger;
DROP PROCEDURE gh_test_bills;
DROP PROCEDURE gh_finish_job;
