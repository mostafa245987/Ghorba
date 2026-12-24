DELIMITER $$
CREATE PROCEDURE gh_scale()
BEGIN
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR (SELECT COUNT(*) FROM users)<>3 OR
    NOT EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Disposable Phase 7 fixture required'; END IF;
  CREATE TEMPORARY TABLE bench_numbers(n INT PRIMARY KEY);
  INSERT INTO bench_numbers WITH RECURSIVE seq AS (SELECT 0 AS n UNION ALL SELECT n+1 FROM seq WHERE n<99)
    SELECT 10000+100*a.n+b.n FROM seq a CROSS JOIN seq b;
  SET @pt=ST_GeomFromText('POINT(31.25 30.05)',4326,'axis-order=long-lat');
  START TRANSACTION;
  INSERT INTO users(user_id,full_name,phone_number,role,governorate_id,neighborhood_id,is_phone_verified,status)
    SELECT n,CONCAT('اختبار ',n),CONCAT('+2010',LPAD(n,8,'0')),'provider',1,1,1,'active' FROM bench_numbers;
  INSERT INTO service_providers(provider_id,user_id,category_id,governorate_id,neighborhood_id,location,bio_ar,inspection_fee)
    SELECT n,n,1,1,1,@pt,IF(MOD(n,10)=0,'كهرباء','صيانة'),50 FROM bench_numbers;
  UPDATE service_providers SET verification_status='approved',moderator_id=3,moderation_revision=1,moderation_reason='اختبار اصطناعي'
    WHERE provider_id BETWEEN 10000 AND 19999;
  INSERT INTO provider_search_documents(provider_id,display_name_ar,bio_ar,services_ar,source_version)
    SELECT provider_id,CONCAT('تجربة ',provider_id),bio_ar,'خدمات',1 FROM service_providers WHERE provider_id BETWEEN 10000 AND 19999;
  INSERT INTO places(place_id,category_id,governorate_id,neighborhood_id,name_ar,address_ar,location)
    SELECT n,2,1,1,CONCAT(IF(MOD(n,10)=0,'صيدلية ','مركز '),n),'شارع تجريبي',@pt FROM bench_numbers;
  INSERT INTO community_posts(post_id,user_id,governorate_id,neighborhood_id,topic_tag,title_ar,body_ar)
    SELECT n,n,1,1,'سؤال',IF(MOD(n,10)=0,'مواصلات','دراسة'),CONCAT('تجربة ',n) FROM bench_numbers;
  INSERT INTO housing_listings(listing_id,owner_id,governorate_id,neighborhood_id,title_ar,description_ar,rent_price,furnishing,property_type,address_ar,location,available_from,status)
    SELECT n,n,1,1,IF(MOD(n,10)=0,'استوديو','شقة'),CONCAT('للاختبار ',n),1000+MOD(n,4000),'furnished','studio','خاص',@pt,'2020-01-01','published' FROM bench_numbers;
  COMMIT;
  IF (SELECT COUNT(*) FROM provider_search_documents WHERE provider_id>=10000)<>10000 OR
     (SELECT COUNT(*) FROM places WHERE place_id>=10000)<>10000 OR
     (SELECT COUNT(*) FROM community_posts WHERE post_id>=10000)<>10000 OR
     (SELECT COUNT(*) FROM housing_listings WHERE listing_id>=10000)<>10000 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Wrong benchmark scale'; END IF;
END$$
CREATE PROCEDURE gh_measure()
BEGIN
  DECLARE sample_no INT DEFAULT 0;
  DECLARE start_at DATETIME(6);
  DECLARE micros BIGINT;
  DECLARE hits INT;
  CREATE TEMPORARY TABLE bench_times(domain_name VARCHAR(20),sample INT,elapsed_us BIGINT,result_count INT);
  WHILE sample_no<=20 DO
    SET start_at=SYSDATE(6);
    SELECT COUNT(*) INTO hits FROM (SELECT p.provider_id FROM service_providers p JOIN provider_search_documents d ON p.provider_id=d.provider_id
      WHERE p.verification_status='approved' AND p.governorate_id=1 AND p.neighborhood_id=1 AND p.category_id=1
        AND MATCH(d.search_ar) AGAINST('+كهرباء' IN BOOLEAN MODE)
      ORDER BY p.avg_rating DESC,p.provider_id LIMIT 20) results;
    SET micros=TIMESTAMPDIFF(MICROSECOND,start_at,SYSDATE(6));
    IF hits<>20 OR micros<=0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid providers sample'; END IF;
    INSERT INTO bench_times VALUES('providers',sample_no,micros,hits);
    SET start_at=SYSDATE(6);
    SELECT COUNT(*) INTO hits FROM (SELECT place_id FROM places WHERE governorate_id=1 AND neighborhood_id=1 AND category_id=2
        AND MATCH(search_ar) AGAINST('+صيدلية' IN BOOLEAN MODE)
      ORDER BY is_verified DESC,avg_rating DESC,place_id LIMIT 20) results;
    SET micros=TIMESTAMPDIFF(MICROSECOND,start_at,SYSDATE(6));
    IF hits<>20 OR micros<=0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid places sample'; END IF;
    INSERT INTO bench_times VALUES('places',sample_no,micros,hits);
    SET start_at=SYSDATE(6);
    SELECT COUNT(*) INTO hits FROM (SELECT p.post_id FROM community_posts p JOIN visible_community_posts v USING(post_id)
      WHERE v.governorate_id=1 AND v.neighborhood_id=1 AND MATCH(p.search_ar) AGAINST('+مواصلات' IN BOOLEAN MODE)
      ORDER BY v.is_pinned DESC,v.created_at DESC,v.post_id DESC LIMIT 20) results;
    SET micros=TIMESTAMPDIFF(MICROSECOND,start_at,SYSDATE(6));
    IF hits<>20 OR micros<=0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid community sample'; END IF;
    INSERT INTO bench_times VALUES('community',sample_no,micros,hits);
    SET start_at=SYSDATE(6);
    SELECT COUNT(*) INTO hits FROM (SELECT h.listing_id FROM housing_listings h JOIN public_housing v USING(listing_id)
      WHERE v.governorate_id=1 AND v.neighborhood_id=1 AND v.rent_price BETWEEN 1000 AND 5000
        AND MATCH(h.search_ar) AGAINST('+استوديو' IN BOOLEAN MODE)
      ORDER BY v.rent_price,v.listing_id LIMIT 20) results;
    SET micros=TIMESTAMPDIFF(MICROSECOND,start_at,SYSDATE(6));
    IF hits<>20 OR micros<=0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid housing sample'; END IF;
    INSERT INTO bench_times VALUES('housing',sample_no,micros,hits);
    SET sample_no=sample_no+1;
  END WHILE;
END$$
DELIMITER ;
CALL gh_scale();
CALL gh_measure();
DROP PROCEDURE gh_measure;
DROP PROCEDURE gh_scale;
