SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_019()
run: BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=19 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=19 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>18 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  START TRANSACTION;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(19,@migration_sha);
-- GeoNames EG.zip PPLC/PPLA city points (CC BY 4.0), not polygon centroids.
-- Preserve existing IDs, spelling, geometry and activation. No ID assumptions.
  -- GeoNames 360630 Cairo
  INSERT INTO governorates(name_ar,center)
    SELECT 'القاهرة',ST_GeomFromText('POINT(31.24967 30.06263)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='القاهرة');
  -- GeoNames 360995 Giza
  INSERT INTO governorates(name_ar,center)
    SELECT 'الجيزة',ST_GeomFromText('POINT(31.20861 30.00944)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الجيزة');
  -- GeoNames 361058 Alexandria
  INSERT INTO governorates(name_ar,center)
    SELECT 'الإسكندرية',ST_GeomFromText('POINT(29.91582 31.20176)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الإسكندرية');
  -- GeoNames 360761 Al Mansurah
  INSERT INTO governorates(name_ar,center)
    SELECT 'الدقهلية',ST_GeomFromText('POINT(31.38069 31.03637)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الدقهلية');
  -- GeoNames 361291 Hurghada
  INSERT INTO governorates(name_ar,center)
    SELECT 'البحر الأحمر',ST_GeomFromText('POINT(33.81291 27.25738)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='البحر الأحمر');
  -- GeoNames 358448 Damanhur
  INSERT INTO governorates(name_ar,center)
    SELECT 'البحيرة',ST_GeomFromText('POINT(30.46823 31.03408)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='البحيرة');
  -- GeoNames 361320 Al Fayyum
  INSERT INTO governorates(name_ar,center)
    SELECT 'الفيوم',ST_GeomFromText('POINT(30.8418 29.30995)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الفيوم');
  -- GeoNames 347497 Tanta
  INSERT INTO governorates(name_ar,center)
    SELECT 'الغربية',ST_GeomFromText('POINT(31.00192 30.78847)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الغربية');
  -- GeoNames 361055 Ismailia
  INSERT INTO governorates(name_ar,center)
    SELECT 'الإسماعيلية',ST_GeomFromText('POINT(32.27225 30.60427)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الإسماعيلية');
  -- GeoNames 349158 Shibin al Kawm
  INSERT INTO governorates(name_ar,center)
    SELECT 'المنوفية',ST_GeomFromText('POINT(31.00904 30.55258)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='المنوفية');
  -- GeoNames 360686 Minya
  INSERT INTO governorates(name_ar,center)
    SELECT 'المنيا',ST_GeomFromText('POINT(30.75813 28.09193)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='المنيا');
  -- GeoNames 359280 Banha
  INSERT INTO governorates(name_ar,center)
    SELECT 'القليوبية',ST_GeomFromText('POINT(31.1842 30.45977)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='القليوبية');
  -- GeoNames 360923 Al Kharjah
  INSERT INTO governorates(name_ar,center)
    SELECT 'الوادي الجديد',ST_GeomFromText('POINT(30.54653 25.45101)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الوادي الجديد');
  -- GeoNames 359493 Zagazig
  INSERT INTO governorates(name_ar,center)
    SELECT 'الشرقية',ST_GeomFromText('POINT(31.502 30.58768)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الشرقية');
  -- GeoNames 359796 Suez
  INSERT INTO governorates(name_ar,center)
    SELECT 'السويس',ST_GeomFromText('POINT(32.52627 29.97371)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='السويس');
  -- GeoNames 359792 Aswan
  INSERT INTO governorates(name_ar,center)
    SELECT 'أسوان',ST_GeomFromText('POINT(32.89942 24.09082)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='أسوان');
  -- GeoNames 359783 Assiut
  INSERT INTO governorates(name_ar,center)
    SELECT 'أسيوط',ST_GeomFromText('POINT(31.18368 27.18096)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='أسيوط');
  -- GeoNames 359173 Bani Suwayf
  INSERT INTO governorates(name_ar,center)
    SELECT 'بني سويف',ST_GeomFromText('POINT(31.09785 29.07441)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='بني سويف');
  -- GeoNames 358619 Port Said
  INSERT INTO governorates(name_ar,center)
    SELECT 'بورسعيد',ST_GeomFromText('POINT(32.3019 31.26531)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='بورسعيد');
  -- GeoNames 358048 Damietta
  INSERT INTO governorates(name_ar,center)
    SELECT 'دمياط',ST_GeomFromText('POINT(31.81332 31.41648)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='دمياط');
  -- GeoNames 354502 Kafr ash Shaykh
  INSERT INTO governorates(name_ar,center)
    SELECT 'كفر الشيخ',ST_GeomFromText('POINT(30.93991 31.11174)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='كفر الشيخ');
  -- GeoNames 352733 Marsa Matruh
  INSERT INTO governorates(name_ar,center)
    SELECT 'مطروح',ST_GeomFromText('POINT(27.23725 31.3529)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='مطروح');
  -- GeoNames 350550 Qina
  INSERT INTO governorates(name_ar,center)
    SELECT 'قنا',ST_GeomFromText('POINT(32.72671 26.16418)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='قنا');
  -- GeoNames 347796 Sohag
  INSERT INTO governorates(name_ar,center)
    SELECT 'سوهاج',ST_GeomFromText('POINT(31.69478 26.55695)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='سوهاج');
  -- GeoNames 359678 El-Tor
  INSERT INTO governorates(name_ar,center)
    SELECT 'جنوب سيناء',ST_GeomFromText('POINT(33.6222 28.24168)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='جنوب سيناء');
  -- GeoNames 361546 Arish
  INSERT INTO governorates(name_ar,center)
    SELECT 'شمال سيناء',ST_GeomFromText('POINT(33.79844 31.13159)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='شمال سيناء');
  -- GeoNames 360502 Luxor
  INSERT INTO governorates(name_ar,center)
    SELECT 'الأقصر',ST_GeomFromText('POINT(32.6421 25.69893)',4326,'axis-order=long-lat')
    WHERE NOT EXISTS (SELECT 1 FROM governorates WHERE name_ar='الأقصر');
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=19;
  COMMIT;
END$$
CALL gh_apply_019()$$
DROP PROCEDURE gh_apply_019$$
DELIMITER ;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
