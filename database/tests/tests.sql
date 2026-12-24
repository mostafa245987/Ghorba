DELIMITER $$
CREATE PROCEDURE gh_verify()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR EXISTS(SELECT 1 FROM users) OR EXISTS(SELECT 1 FROM governorates) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Requires an empty isolated ghorba_test_a or ghorba_test_b';
  END IF;
  IF (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)<>4 OR NOT (@first <=> (SELECT GROUP_CONCAT(applied_at ORDER BY version_no) FROM schema_migrations)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rerun changed migration history';
  END IF;
  START TRANSACTION;
  SET @point=ST_GeomFromText('POINT(31.25 30.05)',4326,'axis-order=long-lat');
  SET @digest=REPEAT('x',32), @sid=UUID_TO_BIN(UUID()), @otp=UUID_TO_BIN(UUID());
  INSERT INTO governorates VALUES(1,'القاهرة',@point,1),(2,'الجيزة',@point,1);
  INSERT INTO neighborhoods VALUES(1,1,'المعادي',@point,1),(2,2,'الدقي',@point,1);
  INSERT INTO users(user_id,full_name,phone_number,governorate_id,neighborhood_id,status,is_phone_verified)
    VALUES(1,'مستخدم تجريبي','+201000000001',1,1,'active',1),(2,'تجربة','+201000000002',2,NULL,'pending',0);
  IF NOT EXISTS(SELECT 1 FROM users WHERE user_id=1 AND role='user' AND password_hash IS NULL AND full_name='مستخدم تجريبي') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='OTP-only Arabic fixture failed';
  END IF;
  INSERT INTO user_addresses(address_id,user_id,governorate_id,neighborhood_id,label,street_details,is_default)
    VALUES(1,1,1,1,'رئيسي','شارع تجريبي',1),(2,1,1,1,'ثانوي','شارع آخر',0);
  INSERT INTO otp_verifications(challenge_id,user_id,phone_number,purpose,code_hash,key_version,expires_at)
    VALUES(@otp,1,'+201000000001','login',@digest,1,NOW(6)+INTERVAL 5 MINUTE);
  INSERT INTO auth_sessions(session_id,user_id,access_token_hash,access_expires_at,expires_at)
    VALUES(@sid,1,@digest,NOW(6)+INTERVAL 15 MINUTE,NOW(6)+INTERVAL 2 DAY);
  INSERT INTO session_refresh_tokens(session_id,token_hash,expires_at) VALUES(@sid,@digest,NOW(6)+INTERVAL 1 DAY);
  INSERT INTO idempotency_requests(actor_user_id,operation,idempotency_key,request_hash)
    VALUES(1,'synthetic','k',@digest),(2,'synthetic','k',@digest);
  INSERT INTO outbox_events(event_id,event_key,event_type,aggregate_type,aggregate_id,payload)
    VALUES(1,'one','synthetic','user','1',JSON_OBJECT('fixture',1));
  INSERT INTO outbox_delivery_attempts(event_id,attempt_number,result) VALUES(1,1,'retry');
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    UPDATE users SET phone_number='+201000000001' WHERE user_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 1'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE users SET phone_number='123' WHERE user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 2'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    UPDATE users SET role='unknown' WHERE user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 3'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE users SET is_phone_verified=0 WHERE user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 4'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE users SET neighborhood_id=2 WHERE user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 5'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE user_addresses SET governorate_id=2 WHERE address_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 6'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    UPDATE user_addresses SET is_default=1 WHERE address_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 7'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1451 SET caught=TRUE;
    DELETE FROM users WHERE user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 8'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE otp_verifications SET attempts=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 9'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE otp_verifications SET code_hash='short';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 10'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE otp_verifications SET expires_at=created_at;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 11'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE otp_verifications SET verified_at=expires_at;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 12'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE otp_verifications SET verified_at=created_at,invalidated_at=created_at;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 13'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO otp_verifications(challenge_id,user_id,phone_number,purpose,code_hash,key_version,expires_at) VALUES(UUID_TO_BIN(UUID()),1,'+201000000001','login',@digest,1,NOW(6)+INTERVAL 1 MINUTE);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 14'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE auth_sessions SET access_expires_at=created_at;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 15'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE session_refresh_tokens SET consumed_at=expires_at;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 16'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO session_refresh_tokens(session_id,token_hash,expires_at) VALUES(@sid,REPEAT('b',32),NOW(6)+INTERVAL 1 DAY);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 17'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO idempotency_requests(actor_user_id,operation,idempotency_key,request_hash) VALUES(1,'synthetic','k',@digest);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 18'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE idempotency_requests SET outcome='succeeded';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 19'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE outbox_events SET status='processing';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 20'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE outbox_events SET status='delivered';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 21'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO outbox_delivery_attempts(event_id,attempt_number,result) VALUES(1,1,'retry');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 22'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO outbox_delivery_attempts(event_id,attempt_number,result) VALUES(99,1,'retry');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected rejection 23'; END IF;
  UPDATE otp_verifications SET invalidated_at=created_at WHERE challenge_id=@otp;
  INSERT INTO otp_verifications(challenge_id,user_id,phone_number,purpose,code_hash,key_version,expires_at)
    VALUES(UUID_TO_BIN(UUID()),1,'+201000000001','login',REPEAT('y',32),1,NOW(6)+INTERVAL 5 MINUTE);
  UPDATE session_refresh_tokens SET consumed_at=issued_at WHERE session_id=@sid;
  INSERT INTO session_refresh_tokens(session_id,token_hash,expires_at) VALUES(@sid,REPEAT('b',32),NOW(6)+INTERVAL 1 DAY);
  ROLLBACK;
  IF EXISTS(SELECT 1 FROM users) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rollback failed'; END IF;
END$$
DELIMITER ;
CALL gh_verify();
DROP PROCEDURE gh_verify;
