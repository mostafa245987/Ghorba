DELIMITER $$
CREATE PROCEDURE gh_verify_homes()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR EXISTS(SELECT 1 FROM housing_listings)
    OR NOT EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Only synthetic fixtures'; END IF;
  IF (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)<>14 OR NOT (@first <=> (SELECT GROUP_CONCAT(applied_at ORDER BY version_no) FROM schema_migrations)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 migration replay failed';
  END IF;
  START TRANSACTION;
  SET @p=ST_GeomFromText('POINT(31.25 30.05)',4326,'axis-order=long-lat');
  SET @far=ST_GeomFromText('POINT(31.26 30.06)',4326,'axis-order=long-lat');
  SET @box=ST_GeomFromText('POLYGON((31.23 30.03,31.27 30.03,31.27 30.07,31.23 30.07,31.23 30.03))',4326,'axis-order=long-lat');
  INSERT INTO housing_listings(listing_id,owner_id,governorate_id,neighborhood_id,title_ar,description_ar,rent_price,furnishing,property_type,address_ar,location,available_from,available_until,status) VALUES
    (1,1,1,1,'إيجـار شَقّة','بجوار الجامعة 🏡',3200.50,'furnished','apartment','عنوان خاص',@p,'2020-01-01',NULL,'published'),
    (2,1,1,1,'ايجار شقة','مسودة',2900,'partial','room','عنوان خاص',@p,'2020-01-01',NULL,'draft'),
    (3,1,1,1,'ايجار شقة','مخفي',2900,'partial','room','عنوان خاص',@p,'2020-01-01',NULL,'hidden'),
    (4,2,1,1,'غرفة','قريبة',900,'unfurnished','room','عنوان خاص',@far,'2020-01-01',NULL,'published'),
    (5,1,1,1,'ايجار شقة','منتهي',1800,'furnished','studio','عنوان خاص',@p,'2020-01-01','2021-01-01','published'),
    (6,1,1,1,'ايجار شقة','مؤجر',1900,'furnished','studio','عنوان خاص',@p,'2020-01-01',NULL,'rented');
  INSERT INTO housing_media(listing_id,image_url) VALUES(1,'https://example.invalid/fixture');
  INSERT INTO saved_housing_listings(user_id,listing_id) VALUES(2,1);
  INSERT INTO roommate_profiles(profile_id,user_id,governorate_id,neighborhood_id,budget_min,budget_max,quiet_level,move_in_date,visibility) VALUES
    (1,1,1,1,1000,2500,3,'2028-01-01','visible'),
    (2,2,1,1,1800,3000,4,'2028-01-07','visible'),
    (3,3,1,1,1700,2300,4,'2028-01-09','private');
  INSERT INTO lifestyle_tags VALUES(1,'early','استيقاظ مبكر');
  INSERT INTO roommate_profile_tags VALUES(1,1,'preferred'),(1,1,'self'),(2,1,'self'),(3,1,'self');
  INSERT INTO budget_categories VALUES(1,'food','طعام','meal'),(2,'transit','مواصلات','bus');
  INSERT INTO budget_items(expense_id,user_id,category_id,expense_date,amount) VALUES
    (1,1,1,'2028-02-01',0.10),(2,1,1,'2028-02-29',0.20),(3,1,2,'2028-02-29',21.55),
    (4,2,1,'2028-02-01',900.30),(5,1,1,'2028-03-01',10),(6,1,1,'2027-02-01',11);
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE housing_listings SET neighborhood_id=2 WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 1 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE housing_listings SET owner_id=99 WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 2 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE housing_listings SET rent_price=0 WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 3 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE housing_listings SET rent_price=-1 WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 4 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE housing_listings SET area_sqm=0 WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 5 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    UPDATE housing_listings SET furnishing='bad' WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 6 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    UPDATE housing_listings SET property_type='bad' WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 7 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    UPDATE housing_listings SET status='bad' WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 8 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE housing_listings SET available_until='2010-01-01' WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 9 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE housing_listings SET title_ar='  ' WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 10 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3617 SET caught=TRUE;
    UPDATE housing_listings SET location=ST_GeomFromText('POINT(31 91)',4326,'axis-order=long-lat') WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 11 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3616 SET caught=TRUE;
    UPDATE housing_listings SET location=ST_GeomFromText('POINT(181 30)',4326,'axis-order=long-lat') WHERE listing_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 12 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO saved_housing_listings(user_id,listing_id) VALUES(2,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 13 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO saved_housing_listings(user_id,listing_id) VALUES(2,99);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 14 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO saved_housing_listings(user_id,listing_id) VALUES(99,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 15 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO housing_media(listing_id,image_url) VALUES(99,'sample');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 16 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO housing_media(listing_id,image_url) VALUES(1,'sample');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 17 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    UPDATE roommate_profiles SET user_id=1 WHERE profile_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 18 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE roommate_profiles SET neighborhood_id=2 WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 19 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE roommate_profiles SET user_id=99 WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 20 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE roommate_profiles SET quiet_level=0 WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 21 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE roommate_profiles SET quiet_level=6 WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 22 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE roommate_profiles SET preferred_quiet_min=5,preferred_quiet_max=2 WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 23 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE roommate_profiles SET budget_min=-1 WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 24 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE roommate_profiles SET budget_max=0 WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 25 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE roommate_profiles SET budget_min=5000 WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 26 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    UPDATE roommate_profiles SET visibility='unknown' WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 27 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1292 SET caught=TRUE;
    UPDATE roommate_profiles SET move_in_date='2027-02-29' WHERE profile_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 28 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO roommate_profile_tags VALUES(99,1,'self');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 29 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO roommate_profile_tags VALUES(1,99,'self');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 30 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO roommate_profile_tags VALUES(1,1,'preferred');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 31 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    INSERT INTO roommate_profile_tags VALUES(1,1,'other');
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 32 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE budget_items SET amount=0 WHERE expense_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 33 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE budget_items SET amount=-0.01 WHERE expense_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 34 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE budget_items SET user_id=99 WHERE expense_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 35 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE budget_items SET category_id=99 WHERE expense_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 36 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1292 SET caught=TRUE;
    UPDATE budget_items SET expense_date='2026-02-29' WHERE expense_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 37 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1292 SET caught=TRUE;
    UPDATE budget_items SET expense_date='0000-00-00' WHERE expense_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 38 missing'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1048 SET caught=TRUE;
    UPDATE budget_items SET expense_date=NULL WHERE expense_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Phase 6 rejection 39 missing'; END IF;
  IF (SELECT COUNT(*) FROM public_housing)<>2 OR EXISTS(SELECT 1 FROM public_housing WHERE listing_id NOT IN (1,4))
    OR EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name IN ('public_housing','visible_roommates')
      AND column_name IN ('owner_id','address_ar','location','user_id','habits','bio_ar','description_ar'))
    OR NOT EXISTS(SELECT 1 FROM housing_listings WHERE listing_id=1 AND BINARY search_ar=BINARY 'ايجار شقة بجوار الجامعة 🏡')
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Publication or Arabic normalization failure'; END IF;
  IF (SELECT COUNT(*) FROM visible_roommates)<>2 OR NOT ((SELECT v.profile_id
    FROM roommate_profiles me
    JOIN visible_roommates v ON v.profile_id<>me.profile_id AND v.governorate_id=me.governorate_id AND v.neighborhood_id=me.neighborhood_id
    JOIN roommate_profiles candidate ON candidate.profile_id=v.profile_id
    WHERE me.user_id=1 AND me.visibility='visible'
      AND v.budget_min<=me.budget_max AND v.budget_max>=me.budget_min
      AND v.quiet_level BETWEEN me.preferred_quiet_min AND me.preferred_quiet_max
      AND me.quiet_level BETWEEN candidate.preferred_quiet_min AND candidate.preferred_quiet_max
      AND ABS(DATEDIFF(v.move_in_date,me.move_in_date))<=14
      AND EXISTS(SELECT 1 FROM roommate_profile_tags want JOIN roommate_profile_tags trait ON trait.tag_id=want.tag_id
        WHERE want.profile_id=me.profile_id AND want.tag_role='preferred' AND trait.profile_id=v.profile_id AND trait.tag_role='self')) <=> 2) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Roommate matching failure'; END IF;
  SAVEPOINT privacy_check;
  UPDATE roommate_profiles SET visibility='paused' WHERE profile_id=2;
  IF EXISTS(SELECT 1 FROM visible_roommates WHERE profile_id<>1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Paused profile visible'; END IF;
  UPDATE users SET status='disabled' WHERE user_id=1;
  IF EXISTS(SELECT 1 FROM visible_roommates) OR EXISTS(SELECT 1 FROM public_housing WHERE listing_id=1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Disabled owner still visible'; END IF;
  ROLLBACK TO privacy_check;
  IF (SELECT COUNT(*) FROM budget_monthly_totals)<>4 OR
    NOT EXISTS(SELECT 1 FROM budget_monthly_totals WHERE user_id=1 AND year_month_key=202802 AND total_egp=21.85) OR
    NOT EXISTS(SELECT 1 FROM budget_monthly_categories WHERE user_id=1 AND year_month_key=202802 AND category_id=1 AND total_egp=0.30) OR
    NOT EXISTS(SELECT 1 FROM budget_monthly_totals WHERE user_id=2 AND year_month_key=202802 AND total_egp=900.30) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Budget scope or exact aggregation failure'; END IF;
  SAVEPOINT before_changes;
  DELETE FROM saved_housing_listings WHERE user_id=2 AND listing_id=1;
  UPDATE budget_items SET amount=42 WHERE expense_id=1;
  UPDATE housing_listings SET status='hidden' WHERE listing_id=1;
  ROLLBACK TO before_changes;
  IF NOT EXISTS(SELECT 1 FROM saved_housing_listings WHERE user_id=2 AND listing_id=1) OR
     NOT EXISTS(SELECT 1 FROM budget_monthly_totals WHERE user_id=1 AND year_month_key=202802 AND total_egp=21.85)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rollback failure'; END IF;
  COMMIT;
  IF (SELECT COUNT(*) FROM housing_listings h JOIN public_housing p USING(listing_id)
    WHERE MATCH(h.search_ar) AGAINST('+ايجار +شقة' IN BOOLEAN MODE) AND p.governorate_id=1 AND p.neighborhood_id=1)<>1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Visible housing fulltext failure'; END IF;
  IF (SELECT COUNT(*) FROM housing_listings h JOIN public_housing p USING(listing_id) WHERE MBRContains(@box,h.location))<>2 OR
    (SELECT COUNT(*) FROM housing_listings h JOIN public_housing p USING(listing_id)
      WHERE MBRContains(@box,h.location) AND ST_Distance(h.location,@p)<=500)<>1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Spatial candidates or exact distance failed'; END IF;
END$$
DELIMITER ;
CALL gh_verify_homes();
DROP PROCEDURE gh_verify_homes;
