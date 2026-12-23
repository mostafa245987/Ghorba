DELIMITER $$
CREATE PROCEDURE gh_verify_directory()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR EXISTS(SELECT 1 FROM users) OR EXISTS(SELECT 1 FROM governorates) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Requires isolated empty test data';
  END IF;
  IF (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)<>7 OR NOT (@first <=> (SELECT GROUP_CONCAT(applied_at ORDER BY version_no) FROM schema_migrations)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Directory migration replay failed';
  END IF;
  START TRANSACTION;
  SET @p=ST_GeomFromText('POINT(31.25 30.05)',4326,'axis-order=long-lat');
  INSERT INTO governorates VALUES(1,'القاهرة',@p,1),(2,'الجيزة',@p,1);
  INSERT INTO neighborhoods VALUES(1,1,'المعادي',@p,1),(2,2,'الدقي',@p,1);
  INSERT INTO users(user_id,full_name,phone_number,role,governorate_id,neighborhood_id,status,is_phone_verified) VALUES
    (1,'مستخدم تجريبي','+201000000001','user',1,1,'active',1),
    (2,'أحمد','+201000000002','provider',1,1,'active',1),
    (3,'مدير تجريبي','+201000000003','admin',1,1,'active',1);
  INSERT INTO emergency_contacts VALUES(1,1,'طوارئ تجريبية','000','test',1);
  INSERT INTO starter_checklist_items VALUES(1,1,'تعرف على الحي','دليل المعادي','required',NULL,1);
  INSERT INTO user_checklist_progress VALUES(1,1,1,1,NOW(6));
  INSERT INTO local_tips(tip_id,governorate_id,neighborhood_id,title_ar,body_ar,author_label) VALUES(1,1,1,'نصيحة','تعرف على المواصلات','تجربة');
  INSERT INTO service_categories VALUES(1,'plumber','سباك','tap','provider_service',1),(2,'pharmacy','صيدلية','medical','local_place',1);
  INSERT INTO service_providers(provider_id,user_id,category_id,governorate_id,neighborhood_id,location,bio_ar,inspection_fee,verification_status,verified_by_admin_id,verified_at,availability_status,rating_sum,reviews_count,completed_jobs_count)
    VALUES(1,2,1,1,1,@p,'فني',50.25,'approved',3,NOW(6),'available',9,2,2);
  INSERT INTO provider_verification_history(provider_id,actor_admin_id,previous_status,new_status,reason) VALUES(1,3,'pending','approved','اختبار');
  INSERT INTO provider_services(provider_id,service_name_ar,indicative_price) VALUES(1,'سِبَاكَة',120.50);
  INSERT INTO provider_portfolio_media(provider_id,image_url) VALUES(1,'https://example.invalid/synthetic');
  INSERT INTO places(place_id,category_id,governorate_id,neighborhood_id,location,name_ar,address_ar,reviews_count,avg_rating)
    VALUES(1,2,1,1,@p,'صَيدليـة','المعادي',1,5);
  INSERT INTO saved_places(user_id,place_id) VALUES(1,1);
  INSERT INTO saved_providers(user_id,provider_id) VALUES(1,1);
  INSERT INTO provider_search_documents(provider_id,display_name_ar,bio_ar,services_ar,source_version)
    SELECT p.provider_id,u.full_name,p.bio_ar,s.service_name_ar,1 FROM service_providers p JOIN users u ON u.user_id=p.user_id JOIN provider_services s ON s.provider_id=p.provider_id;
  IF NOT EXISTS(SELECT 1 FROM service_providers WHERE avg_rating=4.50 AND ABS(ST_Longitude(location)-31.25)<0.0001 AND ABS(ST_Latitude(location)-30.05)<0.0001) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rating or coordinate order failure';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM provider_search_documents WHERE BINARY search_ar=BINARY 'احمد فني سباكة') OR NOT EXISTS(SELECT 1 FROM places WHERE BINARY search_ar=BINARY 'صيدلية المعادي') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Arabic normalization failed';
  END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE local_tips SET neighborhood_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 1'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE user_checklist_progress SET governorate_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 2'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO user_checklist_progress(user_id,checklist_item_id,governorate_id) VALUES(1,1,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 3'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE user_checklist_progress SET completed_at=NULL;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 4'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE emergency_contacts SET phone_number='abc';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 5'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE service_providers SET neighborhood_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 6'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE places SET governorate_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 7'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE service_providers SET category_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 8'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE places SET category_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 9'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE places SET category_id=1,category_kind='provider_service';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 10'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE service_providers SET user_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 11'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_providers SET user_id=1, owner_role='user';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 12'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE service_providers SET verified_by_admin_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 13'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_providers SET verified_at=NULL;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 14'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_providers SET verification_status='suspended';
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 15'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE provider_verification_history SET actor_admin_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 16'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE provider_verification_history SET new_status=previous_status;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 17'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_providers SET inspection_fee=-1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 18'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE provider_services SET indicative_price=-1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 19'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO saved_places(user_id,place_id) VALUES(1,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 20'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO saved_providers(user_id,provider_id) VALUES(1,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 21'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO saved_providers(user_id,provider_id) VALUES(1,99);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 22'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO saved_places(user_id,place_id) VALUES(1,99);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 23'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_providers SET rating_sum=11;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 24'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_providers SET rating_sum=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 25'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE service_providers SET completed_jobs_count=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 26'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE places SET avg_rating=5.01;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 27'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE places SET reviews_count=0;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 28'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE provider_search_documents SET source_version=0;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 29'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3617 SET caught=TRUE;
    UPDATE places SET location=ST_GeomFromText('POINT(31 91)',4326,'axis-order=long-lat');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 30'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3616 SET caught=TRUE;
    UPDATE service_providers SET location=ST_GeomFromText('POINT(181 30)',4326,'axis-order=long-lat');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected directory rejection 31'; END IF;
  COMMIT;
  IF NOT EXISTS(SELECT 1 FROM provider_search_documents WHERE MATCH(search_ar) AGAINST('+سباكة' IN BOOLEAN MODE)) OR NOT EXISTS(SELECT 1 FROM places WHERE MATCH(search_ar) AGAINST('+صيدلية' IN BOOLEAN MODE)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Arabic fulltext lookup failed';
  END IF;
END$$
DELIMITER ;
CALL gh_verify_directory();
DROP PROCEDURE gh_verify_directory;
