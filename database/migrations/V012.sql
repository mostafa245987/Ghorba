SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_012()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=12 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=12 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>11 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(12,@migration_sha);
CREATE TABLE payment_transactions (
  transaction_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  invoice_id BIGINT UNSIGNED NOT NULL,
  actor_user_id BIGINT UNSIGNED NOT NULL,
  operation ENUM('settle','zero_settlement','refund') NOT NULL,
  method ENUM('cash','instapay','none') NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  currency CHAR(3) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'EGP',
  original_transaction_id BIGINT UNSIGNED,
  idempotency_key VARBINARY(128) NOT NULL,
  request_hash VARBINARY(32) NOT NULL,
  simulation_reference VARBINARY(64) NOT NULL UNIQUE,
  result ENUM('succeeded','declined') NOT NULL,
  effective_kind TINYINT GENERATED ALWAYS AS (IF(result='succeeded',IF(operation='refund',2,1),NULL)) STORED,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE(actor_user_id,operation,idempotency_key),
  UNIQUE(invoice_id,effective_kind),
  UNIQUE(invoice_id,transaction_id),
  FOREIGN KEY(invoice_id) REFERENCES invoices(invoice_id),
  FOREIGN KEY(actor_user_id) REFERENCES users(user_id),
  FOREIGN KEY(invoice_id,original_transaction_id) REFERENCES payment_transactions(invoice_id,transaction_id),
  CHECK (OCTET_LENGTH(request_hash)=32 AND OCTET_LENGTH(idempotency_key)>0 AND OCTET_LENGTH(simulation_reference)>0),
  CHECK (currency='EGP' AND (operation='refund')=(original_transaction_id IS NOT NULL)),
  CHECK ((operation='zero_settlement' AND amount=0 AND method='none') OR (operation<>'zero_settlement' AND amount>0 AND method<>'none'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE payment_disputes (
  dispute_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  invoice_id BIGINT UNSIGNED NOT NULL UNIQUE,
  opened_by_user_id BIGINT UNSIGNED NOT NULL,
  reason VARCHAR(500) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  status ENUM('open','resolved','dismissed') NOT NULL DEFAULT 'open',
  resolved_by_admin_id BIGINT UNSIGNED,
  resolved_at DATETIME(6),
  resolution VARCHAR(500),
  FOREIGN KEY(invoice_id,opened_by_user_id) REFERENCES invoices(invoice_id,user_id),
  FOREIGN KEY(resolved_by_admin_id) REFERENCES users(user_id),
  CHECK (TRIM(reason)<>'' AND ((status='open' AND resolved_by_admin_id IS NULL AND resolved_at IS NULL AND resolution IS NULL)
    OR (status<>'open' AND resolved_by_admin_id IS NOT NULL AND resolved_at>=created_at AND resolved_at IS NOT NULL AND resolution IS NOT NULL AND TRIM(resolution)<>'')))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE warranties (
  invoice_id BIGINT UNSIGNED PRIMARY KEY,
  transaction_id BIGINT UNSIGNED NOT NULL UNIQUE,
  certificate_code VARCHAR(64) CHARACTER SET ascii NOT NULL UNIQUE,
  starts_at DATETIME(6) NOT NULL,
  duration_days TINYINT UNSIGNED NOT NULL DEFAULT 14,
  expires_at DATETIME(6) GENERATED ALWAYS AS (starts_at+INTERVAL 14 DAY) STORED,
  claimed_at DATETIME(6),
  FOREIGN KEY(invoice_id,transaction_id) REFERENCES payment_transactions(invoice_id,transaction_id),
  CHECK (duration_days=14 AND (claimed_at IS NULL OR (claimed_at>=starts_at AND claimed_at<expires_at)))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE provider_earnings_ledger (
  transaction_id BIGINT UNSIGNED PRIMARY KEY,
  invoice_id BIGINT UNSIGNED NOT NULL,
  provider_id BIGINT UNSIGNED NOT NULL,
  signed_amount DECIMAL(10,2) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX(provider_id,created_at),
  FOREIGN KEY(invoice_id,transaction_id) REFERENCES payment_transactions(invoice_id,transaction_id),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE provider_reviews (
  review_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT UNSIGNED NOT NULL UNIQUE,
  user_id BIGINT UNSIGNED NOT NULL,
  provider_id BIGINT UNSIGNED NOT NULL,
  rating TINYINT NOT NULL,
  review_tags JSON NOT NULL,
  comment_ar TEXT,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX(provider_id,created_at),
  FOREIGN KEY(booking_id,user_id,provider_id) REFERENCES service_bookings(booking_id,user_id,provider_id),
  CHECK (rating BETWEEN 1 AND 5 AND JSON_TYPE(review_tags)='ARRAY')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE SQL SECURITY INVOKER VIEW invoice_balances AS
SELECT i.invoice_id,i.total_amount,p.created_at AS paid_at,
 CASE WHEN r.transaction_id IS NOT NULL THEN 'refunded' WHEN d.status='open' THEN 'disputed'
      WHEN p.transaction_id IS NOT NULL THEN 'paid' ELSE 'unpaid' END AS payment_status
FROM invoices i
LEFT JOIN payment_transactions p ON p.invoice_id=i.invoice_id AND p.effective_kind=1
LEFT JOIN payment_transactions r ON r.invoice_id=i.invoice_id AND r.effective_kind=2
LEFT JOIN payment_disputes d ON d.invoice_id=i.invoice_id
WHERE i.issued_at IS NOT NULL;
CREATE SQL SECURITY INVOKER VIEW warranty_state AS
SELECT w.*, CASE WHEN b.payment_status='refunded' THEN 'voided' WHEN w.claimed_at IS NOT NULL THEN 'claimed'
 WHEN NOW(6)>=w.expires_at THEN 'expired' ELSE 'active' END AS status
FROM warranties w JOIN invoice_balances b ON b.invoice_id=w.invoice_id;
END$$
DELIMITER ;
CALL gh_apply_012();
DROP PROCEDURE gh_apply_012;
DELIMITER $$
CREATE TRIGGER IF NOT EXISTS gh_pay BEFORE INSERT ON payment_transactions FOR EACH ROW
BEGIN
  DECLARE due DECIMAL(10,2);
  DECLARE customer,paid,old_invoice BIGINT UNSIGNED;
  DECLARE tender VARCHAR(16) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
  DECLARE old_hash VARBINARY(32);
  DECLARE old_amount DECIMAL(10,2);
  DECLARE old_method VARBINARY(16);
  DECLARE old_original BIGINT UNSIGNED;
  DECLARE admin_ok BOOLEAN DEFAULT FALSE;
  SELECT total_amount,user_id,payment_method INTO due,customer,tender FROM invoices
    WHERE invoice_id=NEW.invoice_id AND issued_at IS NOT NULL FOR UPDATE;
  IF due IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Issued invoice required'; END IF;
  SELECT request_hash,invoice_id,amount,method,original_transaction_id INTO old_hash,old_invoice,old_amount,old_method,old_original FROM payment_transactions
    WHERE actor_user_id=NEW.actor_user_id AND operation=NEW.operation AND idempotency_key=NEW.idempotency_key FOR SHARE;
  IF old_hash IS NOT NULL THEN
    IF old_hash<>NEW.request_hash OR old_invoice<>NEW.invoice_id OR old_amount<>NEW.amount OR
       old_method<>BINARY NEW.method OR NOT (old_original<=>NEW.original_transaction_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Conflicting payment retry';
    ELSE SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Replay existing payment result'; END IF;
  END IF;
  IF NEW.amount<>due OR (due=0 AND (NEW.operation<>'zero_settlement' OR NEW.method<>'none')) OR
    (due>0 AND (NEW.method<>tender OR NEW.operation='zero_settlement')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Full exact amount and matching method required';
  END IF;
  IF NEW.operation='refund' THEN
    SELECT role='admin' AND status='active' INTO admin_ok FROM users WHERE user_id=NEW.actor_user_id FOR SHARE;
    SELECT transaction_id INTO paid FROM payment_transactions
      WHERE invoice_id=NEW.invoice_id AND effective_kind=1 AND operation='settle' FOR SHARE;
    IF NOT admin_ok OR paid IS NULL OR NOT (NEW.original_transaction_id<=>paid)
      OR EXISTS(SELECT 1 FROM payment_disputes WHERE invoice_id=NEW.invoice_id AND status='open' FOR SHARE) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid or disputed refund';
    END IF;
  ELSEIF NEW.actor_user_id<>customer THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Customer settlement only';
  END IF;
  SET NEW.created_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_post_payment AFTER INSERT ON payment_transactions FOR EACH ROW
BEGIN
  IF NEW.result='succeeded' THEN
    INSERT INTO provider_earnings_ledger(transaction_id,invoice_id,provider_id,signed_amount)
      SELECT NEW.transaction_id,NEW.invoice_id,provider_id,
        IF(NEW.operation='refund',-1,1)*(inspection_amount+labor_amount+parts_amount-provider_discount)
      FROM invoices WHERE invoice_id=NEW.invoice_id;
    IF NEW.operation<>'refund' THEN
      INSERT INTO warranties(invoice_id,transaction_id,certificate_code,starts_at)
        VALUES(NEW.invoice_id,NEW.transaction_id,CONCAT('GH-W-',NEW.transaction_id),NEW.created_at);
    END IF;
  END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_check_entry BEFORE INSERT ON provider_earnings_ledger FOR EACH ROW
BEGIN
  IF NOT EXISTS(SELECT 1 FROM payment_transactions p JOIN invoices i ON i.invoice_id=p.invoice_id
    WHERE p.transaction_id=NEW.transaction_id AND p.invoice_id=NEW.invoice_id AND p.result='succeeded' AND i.provider_id=NEW.provider_id
    AND NEW.signed_amount=IF(p.operation='refund',-1,1)*(i.inspection_amount+i.labor_amount+i.parts_amount-i.provider_discount))
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Unmatched earnings entry'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_certificate BEFORE INSERT ON warranties FOR EACH ROW
BEGIN
  IF NEW.claimed_at IS NOT NULL OR NOT EXISTS(SELECT 1 FROM payment_transactions
    WHERE transaction_id=NEW.transaction_id AND invoice_id=NEW.invoice_id AND effective_kind=1 AND created_at=NEW.starts_at)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing successful settlement'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_claim BEFORE UPDATE ON warranties FOR EACH ROW
BEGIN
  DECLARE locked_id BIGINT UNSIGNED;
  SELECT invoice_id INTO locked_id FROM invoices WHERE invoice_id=OLD.invoice_id FOR UPDATE;
  IF OLD.claimed_at IS NOT NULL OR NEW.claimed_at IS NULL OR NEW.invoice_id<>OLD.invoice_id OR NEW.transaction_id<>OLD.transaction_id
    OR BINARY NEW.certificate_code<>BINARY OLD.certificate_code OR NEW.starts_at<>OLD.starts_at OR NEW.duration_days<>14 OR NOW(6)>=OLD.expires_at
    OR EXISTS(SELECT 1 FROM payment_transactions WHERE invoice_id=OLD.invoice_id AND effective_kind=2 FOR SHARE)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid warranty change'; END IF;
  SET NEW.claimed_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_keep_warranty BEFORE DELETE ON warranties FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Keep warranty'$$
CREATE TRIGGER IF NOT EXISTS gh_open_dispute BEFORE INSERT ON payment_disputes FOR EACH ROW
BEGIN
  DECLARE locked_id BIGINT UNSIGNED;
  SELECT invoice_id INTO locked_id FROM invoices WHERE invoice_id=NEW.invoice_id FOR UPDATE;
  IF NEW.status<>'open' OR NOT EXISTS(SELECT 1 FROM payment_transactions WHERE invoice_id=NEW.invoice_id AND effective_kind=1 FOR SHARE)
    OR EXISTS(SELECT 1 FROM payment_transactions WHERE invoice_id=NEW.invoice_id AND effective_kind=2 FOR SHARE)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Settled unrefunded invoice required'; END IF;
  SET NEW.created_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_close_dispute BEFORE UPDATE ON payment_disputes FOR EACH ROW
BEGIN
  IF OLD.status<>'open' OR NEW.status='open' OR NEW.invoice_id<>OLD.invoice_id OR NEW.dispute_id<>OLD.dispute_id
    OR NEW.opened_by_user_id<>OLD.opened_by_user_id OR NEW.created_at<>OLD.created_at OR BINARY NEW.reason<>BINARY OLD.reason
    OR NOT EXISTS(SELECT 1 FROM users WHERE user_id=NEW.resolved_by_admin_id AND role='admin' AND status='active' FOR SHARE)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Active admin resolution only'; END IF;
  SET NEW.resolved_at=NOW(6);
END$$
CREATE TRIGGER IF NOT EXISTS gh_keep_dispute BEFORE DELETE ON payment_disputes FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Keep dispute'$$
CREATE TRIGGER IF NOT EXISTS gh_review_completed BEFORE INSERT ON provider_reviews FOR EACH ROW
BEGIN
  IF NOT EXISTS(SELECT 1 FROM service_bookings WHERE booking_id=NEW.booking_id AND status='completed' FOR SHARE)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Completed booking required for review'; END IF;
END$$
CREATE TRIGGER IF NOT EXISTS gh_review_sum AFTER INSERT ON provider_reviews FOR EACH ROW
UPDATE service_providers SET rating_sum=rating_sum+NEW.rating,reviews_count=reviews_count+1 WHERE provider_id=NEW.provider_id$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_payment_transactions_UPDATE BEFORE UPDATE ON payment_transactions FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable payment_transactions'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_payment_transactions_DELETE BEFORE DELETE ON payment_transactions FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable payment_transactions'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_provider_earnings_ledger_UPDATE BEFORE UPDATE ON provider_earnings_ledger FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable provider_earnings_ledger'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_provider_earnings_ledger_DELETE BEFORE DELETE ON provider_earnings_ledger FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable provider_earnings_ledger'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_provider_reviews_UPDATE BEFORE UPDATE ON provider_reviews FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable provider_reviews'$$
CREATE TRIGGER IF NOT EXISTS gh_fixed_provider_reviews_DELETE BEFORE DELETE ON provider_reviews FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Immutable provider_reviews'$$
DELIMITER ;
UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=12 AND applied_at IS NULL AND body_sha256=@migration_sha;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
