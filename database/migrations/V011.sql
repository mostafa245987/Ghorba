SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_011()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=11 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=11 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>10 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(11,@migration_sha);

END$$
DELIMITER ;
CALL gh_apply_011();
DROP PROCEDURE gh_apply_011;
DELIMITER $$
CREATE TRIGGER IF NOT EXISTS gh_eligible BEFORE INSERT ON service_bookings FOR EACH ROW PRECEDES gh_booking_start
BEGIN
  DECLARE account_ok,profile_ok,offering_ok BOOLEAN DEFAULT FALSE;
  SELECT role='provider' AND status='active' INTO account_ok FROM users WHERE user_id=NEW.technician_id FOR SHARE;
  SELECT verification_status='approved' AND user_id=NEW.technician_id INTO profile_ok
    FROM service_providers WHERE provider_id=NEW.provider_id FOR SHARE;
  SELECT is_active=1 AND provider_id=NEW.provider_id INTO offering_ok
    FROM provider_services WHERE provider_service_id=NEW.provider_service_id FOR SHARE;
  IF NOT (account_ok AND profile_ok AND offering_ok) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ineligible account, provider or service'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_actor BEFORE UPDATE ON service_bookings FOR EACH ROW PRECEDES gh_booking_change
BEGIN
  IF (NEW.status='cancelled' AND NEW.changed_by_user_id NOT IN (OLD.user_id,OLD.technician_id))
     OR (NEW.status<>'cancelled' AND NEW.changed_by_user_id<>OLD.technician_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Wrong recorded actor';
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_job_count AFTER UPDATE ON service_bookings FOR EACH ROW FOLLOWS gh_booking_changed
BEGIN
  IF NEW.status='completed' THEN
    UPDATE service_providers SET completed_jobs_count=completed_jobs_count+1 WHERE provider_id=NEW.provider_id;
  END IF;
END$$
CREATE PROCEDURE gh_invoice_schema()
BEGIN
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=11 AND applied_at IS NULL) THEN
CREATE TABLE promotions (
  promotion_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code VARBINARY(64) NOT NULL UNIQUE,
  eligibility_type ENUM('first_booking','once_per_user') NOT NULL,
  discount_value DECIMAL(10,2) NOT NULL,
  starts_at DATETIME(6) NOT NULL,
  ends_at DATETIME(6) NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  CHECK (discount_value>0 AND ends_at>starts_at AND is_active IN (0,1) AND OCTET_LENGTH(code)>0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE invoices (
  invoice_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  invoice_number VARBINARY(64) NOT NULL UNIQUE,
  booking_id BIGINT UNSIGNED NOT NULL UNIQUE,
  user_id BIGINT UNSIGNED NOT NULL,
  provider_id BIGINT UNSIGNED NOT NULL,
  customer_snapshot JSON NOT NULL,
  provider_snapshot JSON NOT NULL,
  service_snapshot JSON NOT NULL,
  payment_method ENUM('cash','instapay') NOT NULL,
  promotion_id BIGINT UNSIGNED,
  inspection_amount DECIMAL(10,2) NOT NULL DEFAULT 0,
  labor_amount DECIMAL(10,2) NOT NULL DEFAULT 0,
  parts_amount DECIMAL(10,2) NOT NULL DEFAULT 0,
  platform_fee DECIMAL(10,2) NOT NULL DEFAULT 0,
  discount_amount DECIMAL(10,2) NOT NULL DEFAULT 0,
  provider_discount DECIMAL(10,2) NOT NULL DEFAULT 0,
  platform_discount DECIMAL(10,2) GENERATED ALWAYS AS (discount_amount-provider_discount) STORED,
  total_amount DECIMAL(10,2) GENERATED ALWAYS AS (inspection_amount+labor_amount+parts_amount+platform_fee-discount_amount) STORED,
  issued_at DATETIME(6),
  UNIQUE(invoice_id,user_id),
  INDEX(provider_id,issued_at),
  INDEX(user_id,issued_at),
  FOREIGN KEY(booking_id,user_id,provider_id) REFERENCES service_bookings(booking_id,user_id,provider_id),
  FOREIGN KEY(promotion_id) REFERENCES promotions(promotion_id),
  CHECK (OCTET_LENGTH(invoice_number)>0 AND total_amount>=0 AND provider_discount BETWEEN 0 AND discount_amount AND provider_discount<=inspection_amount+labor_amount+parts_amount)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE invoice_line_items (
  line_item_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  invoice_id BIGINT UNSIGNED NOT NULL,
  line_type ENUM('inspection','labor','parts','platform_fee') NOT NULL,
  description_ar VARCHAR(250) NOT NULL,
  quantity DECIMAL(8,2) NOT NULL,
  unit_price DECIMAL(10,2) NOT NULL,
  line_total DECIMAL(10,2) GENERATED ALWAYS AS (ROUND(quantity*unit_price,2)) STORED,
  INDEX(invoice_id,line_type),
  FOREIGN KEY(invoice_id) REFERENCES invoices(invoice_id),
  CHECK (quantity>0 AND unit_price>=0 AND TRIM(description_ar)<>'')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE promotion_redemptions (
  invoice_id BIGINT UNSIGNED PRIMARY KEY,
  promotion_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  redeemed_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE(promotion_id,user_id),
  FOREIGN KEY(invoice_id,user_id) REFERENCES invoices(invoice_id,user_id),
  FOREIGN KEY(promotion_id) REFERENCES promotions(promotion_id),
  CHECK (amount>0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
  END IF;
END$$
CALL gh_invoice_schema()$$
DROP PROCEDURE gh_invoice_schema$$
CREATE TRIGGER IF NOT EXISTS gh_invoice_open BEFORE INSERT ON invoices FOR EACH ROW
BEGIN
  DECLARE svc,addr JSON;
  DECLARE method VARCHAR(20);
  DECLARE cust,tech VARCHAR(160);
  SELECT b.service_snapshot,b.address_snapshot,b.payment_method,u.full_name,t.full_name
    INTO svc,addr,method,cust,tech
    FROM service_bookings b JOIN users u ON u.user_id=b.user_id JOIN users t ON t.user_id=b.technician_id
    WHERE b.booking_id=NEW.booking_id AND b.status='completed' FOR SHARE;
  IF svc IS NULL OR NEW.issued_at IS NOT NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Draft requires completed booking'; END IF;
  SET NEW.customer_snapshot=JSON_OBJECT('name',cust,'address',addr),NEW.provider_snapshot=JSON_OBJECT('name',tech),
      NEW.service_snapshot=svc, NEW.payment_method=method, NEW.promotion_id=NULL, NEW.inspection_amount=0,NEW.labor_amount=0,
      NEW.parts_amount=0, NEW.platform_fee=0, NEW.discount_amount=0, NEW.provider_discount=0;
END$$
CREATE TRIGGER IF NOT EXISTS gh_line_INSERT BEFORE INSERT ON invoice_line_items FOR EACH ROW
BEGIN
  DECLARE draft BOOLEAN DEFAULT FALSE;
  SELECT issued_at IS NULL INTO draft FROM invoices WHERE invoice_id=NEW.invoice_id FOR UPDATE;
  IF NOT draft THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Only draft lines are editable'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_line_UPDATE BEFORE UPDATE ON invoice_line_items FOR EACH ROW
BEGIN
  DECLARE draft BOOLEAN DEFAULT FALSE;
  SELECT issued_at IS NULL INTO draft FROM invoices WHERE invoice_id=NEW.invoice_id FOR UPDATE;
  IF NOT draft OR OLD.invoice_id<>NEW.invoice_id THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Only draft lines are editable'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_line_DELETE BEFORE DELETE ON invoice_line_items FOR EACH ROW
BEGIN
  DECLARE draft BOOLEAN DEFAULT FALSE;
  SELECT issued_at IS NULL INTO draft FROM invoices WHERE invoice_id=OLD.invoice_id FOR UPDATE;
  IF NOT draft THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Only draft lines are editable'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_issue BEFORE UPDATE ON invoices FOR EACH ROW
BEGIN
  DECLARE n INT;
  DECLARE inspect,labor,parts,fee,discount DECIMAL(10,2) DEFAULT 0;
  DECLARE first_only BOOLEAN;
  DECLARE locked_user,prior_job BIGINT UNSIGNED;
  IF OLD.issued_at IS NOT NULL OR NEW.issued_at IS NULL OR NEW.invoice_id<>OLD.invoice_id OR NEW.invoice_number<>OLD.invoice_number
     OR NEW.booking_id<>OLD.booking_id OR NEW.user_id<>OLD.user_id OR NEW.provider_id<>OLD.provider_id
     OR NEW.customer_snapshot<>OLD.customer_snapshot OR NEW.provider_snapshot<>OLD.provider_snapshot
     OR NEW.service_snapshot<>OLD.service_snapshot OR NEW.payment_method<>OLD.payment_method THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Only draft issuance allowed';
  END IF;
  SELECT COUNT(*),SUM(IF(line_type='inspection',line_total,0)),SUM(IF(line_type='labor',line_total,0)),
    SUM(IF(line_type='parts',line_total,0)),SUM(IF(line_type='platform_fee',line_total,0))
    INTO n,inspect,labor,parts,fee FROM invoice_line_items WHERE invoice_id=OLD.invoice_id FOR UPDATE;
  IF n=0 OR inspect<>(SELECT inspection_fee_snapshot FROM service_bookings WHERE booking_id=OLD.booking_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lines or wrong inspection fee';
  END IF;
  IF NEW.promotion_id IS NOT NULL THEN
    SELECT user_id INTO locked_user FROM users WHERE user_id=OLD.user_id FOR UPDATE;
    SELECT discount_value,eligibility_type='first_booking' INTO discount,first_only FROM promotions
      WHERE promotion_id=NEW.promotion_id AND is_active=1 AND starts_at<=NOW(6) AND ends_at>NOW(6) FOR SHARE;
    IF discount=0 OR discount>inspect+labor+parts+fee THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Promotion inactive or exceeds total'; END IF;
    IF first_only THEN
      SELECT booking_id INTO prior_job FROM service_bookings WHERE user_id=OLD.user_id AND status='completed'
        ORDER BY completed_at,booking_id LIMIT 1 FOR SHARE;
      IF prior_job IS NULL OR prior_job<>OLD.booking_id THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='First completed job only'; END IF;
    END IF;
  END IF;
  SET NEW.issued_at=NOW(6), NEW.inspection_amount=inspect,NEW.labor_amount=labor,NEW.parts_amount=parts,
    NEW.platform_fee=fee,NEW.discount_amount=discount;
END$$
CREATE TRIGGER IF NOT EXISTS gh_redeem AFTER UPDATE ON invoices FOR EACH ROW
BEGIN
  IF NEW.promotion_id IS NOT NULL THEN
    INSERT INTO promotion_redemptions(invoice_id,promotion_id,user_id,amount) VALUES(NEW.invoice_id,NEW.promotion_id,NEW.user_id,NEW.discount_amount);
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_check_redemption BEFORE INSERT ON promotion_redemptions FOR EACH ROW
BEGIN
  IF NOT EXISTS(SELECT 1 FROM invoices WHERE invoice_id=NEW.invoice_id AND issued_at IS NOT NULL AND promotion_id=NEW.promotion_id AND discount_amount=NEW.amount)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Unmatched redemption'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_invoice_keep BEFORE DELETE ON invoices FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Keep invoice'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_promotion_redemptions_UPDATE BEFORE UPDATE ON promotion_redemptions FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable promotion_redemptions'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_promotion_redemptions_DELETE BEFORE DELETE ON promotion_redemptions FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable promotion_redemptions'$$
DELIMITER ;
UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=11 AND applied_at IS NULL AND body_sha256=@migration_sha;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
