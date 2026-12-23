SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_017()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=17 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=17 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>16 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(17,@migration_sha);
INSERT INTO service_categories(slug,name_ar,icon_key,category_kind,sort_order)
SELECT src.slug,src.label_ar,src.icon,src.kind,src.position_no FROM (
  SELECT 'restaurants' slug,'مطاعم وكافيهات' label_ar,'restaurant' icon,'local_place' kind,1 position_no
  UNION ALL SELECT 'hospitals','مستشفيات وعيادات','local_hospital_outlined','local_place',2
  UNION ALL SELECT 'pharmacies','صيدليات ٢٤ س','medication_outlined','local_place',3
  UNION ALL SELECT 'supermarket','سوبرماركت','shopping_cart_outlined','local_place',4
  UNION ALL SELECT 'technicians','صنايعية وفنيين','handyman_outlined','provider_service',5
) src LEFT JOIN service_categories c ON c.slug=src.slug WHERE c.category_id IS NULL;
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=17;
END$$
DELIMITER ;
CALL gh_apply_017();
DROP PROCEDURE gh_apply_017;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
