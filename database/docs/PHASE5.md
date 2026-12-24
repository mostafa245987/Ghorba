# Phase 5 • Booking safeguards and simulated finance

> Historical phase notes. Run commands from the database directory; see [current folder layout](../README.md#folder-layout), [ERD](../erd/Ghorba.drawio), and [SQL tests](../tests/).

This database-only release follows 7d34d51baf96f61b582ba8eff21471e76774dbd4 on db/identity. V001–V010 remain byte-identical. V011 and V012 add 9 tables, 14 foreign keys, 30 triggers and two invoker views. Cumulative totals are 45 base tables, 68 foreign keys, 47 triggers and 5 views. See the last two pages of Ghorba.drawio. Foreign key arrows point to parents. Repeated boxes reference the same table.

## Execution order

Use the required guarded runner in README.md. The original Phase 4 tests must run at V010. The phase4 mode stops there. The check mode next applies V011, runs independent stricter fixtures, applies V012, records applied timestamps, reruns V001–V012, checks unchanged metadata and exercises settlement. Run only in isolated disposable schemas.

```bash
bash scripts/offline.sh apply lock-zero lock-null checksum phase4
bash scripts/offline.sh check check
```

V011 records its dirty marker under the schema lock. The booking guards are installed first. A second migration helper creates the invoice tables only while the V011 marker is incomplete. Trigger creation uses IF NOT EXISTS under the same lock. A crash may leave partial DDL and helper routines. Never bypass a dirty marker. Restore a known backup or rebuild a disposable test directory. The checksum protects source history and does not audit manual trigger changes. Do not allow application writes during upgrades.

## V011 business rules

1. New bookings take shared locks in account, provider, offering order. The linked account must be an active provider, the profile approved and the offering active. Existing address, provider, service, slot and participant FKs still apply. The prior emergency flag, distance, availability and scheduling policies are unchanged. No new emergency availability gate was introduced. Eligibility at booking time is distinct from handling an already assigned job after suspension.
2. Only the recorded technician may confirm, depart, inspect, start work or complete. Either participant may cancel from pending, confirmed or en route. The V010 history constraint still rejects illegal edges. Completed jobs increment the provider counter once in the same statement. Database IDs cannot prove caller identity.
3. **invoices** accepts a completed booking tuple once. The draft captures the customer name and booking address, technician name, service and intended payment method. Invoice number and participant identities are immutable. **invoice_line_items** locks the parent and permits changes only before issuance. Set issued_at to NOW(6) on the draft to request issuance. The trigger sets database time, locks and sums the lines, requires a matching inspection fee, and derives each amount. Only one draft per booking is allowed. Correct drafts before finalization. Issued headers and lines cannot be edited or deleted.
4. Amounts are EGP DECIMAL(10,2). Round each quantity times unit price to two decimal places, then add inspection, labor, parts and platform fee and subtract the discount. Display snapshots survive source edits. Example from the fixture: 50.25 + 30.03 + 2.78 + 3.00 − 5.00 = 81.06.
5. **promotions** defines a positive fixed discount and a half-open active window. **promotion_redemptions** is immutable, one per invoice and once per customer per promotion. The provisional first-booking rule selects the earliest completed booking by completion timestamp then ID. Cancellation does not qualify. Full refunds retain the redemption. Invalid or over-large discounts fail issuance. Write promotion_id and provider_discount together at issuance. The latter is the provider-funded amount. The platform-funded remainder is stored as a generated value. An omitted provider share defaults to zero. No commission rate or real payout agreement is assumed.

## V012 business rules

- **payment_transactions** is an append-only simulation journal. The invoice is locked before checking the retry key and amount. Scope is actor, operation and binary key. The database checks digest, invoice, amount, method and original reference against an existing request. A matching retry raises a replay signal and a mismatching retry raises a conflict signal. Both prevent insertion. A later service must canonicalize inputs, generate digests, authenticate the actor, retrieve committed results on retries and translate errors. The result flag represents a synthetic decision only. No payment processor, real credentials or transfer is involved.
- Only successful entries occupy a unique settlement or refund slot per invoice. Declines remain in history and produce no earnings or warranty. Nonzero settlements must match the exact invoice amount and intended simulated method. Free invoices require an explicit zero_settlement with method none and amount zero. No cash is collected. Only an active recorded admin can refund the full successful nonzero settlement on the same invoice, once. No partial refunds or zero reversals.
- **payment_disputes** allows one customer dispute on a settled, unrefunded invoice. An open dispute blocks refunds. An active recorded admin resolves or dismisses with a reason. Resolution and refund are separate decisions. **invoice_balances** derives unpaid, paid, disputed or refunded plus the original paid time from successful journal entries and dispute state. Drafts are excluded.
- **warranties** creates one certificate at successful settlement of a completed invoiced job, including a free job. UTC validity is [start, start + 14 days). A successful refund voids coverage through **warranty_state** while preserving the certificate and any claim. One claim timestamp may be recorded inside the window. A claim here records receipt only. This provisional policy includes inspection-only completions and does not pause coverage during a dispute.
- **provider_earnings_ledger** records one immutable signed entry per successful settlement or refund. Credited amount equals inspection + labor + parts − provider-funded discount. The platform fee is excluded. A refund reverses the exact amount. A fully discounted service may still earn a provider credit if the platform funds it. Confirm funding, fee allocation, first-job interpretation, refund and warranty policies before any real integration.
- **provider_reviews** permits a single immutable 1–5 review by the matching customer for a completed booking, independent of payment. Atomic increments update rating_sum and reviews_count. V007 computes the rounded average. The synthetic provider starts with two imported completed jobs and nine stars across two historical reviews. Three new completed jobs and two reviews (5 and 1) yield five jobs, 15 stars, four reviews and 3.75 average. No historical counters are silently reset. Reconcile imported totals and pre-V011 completions before applying to any populated non-test system. Restrict direct counter writes to trusted migrations and triggers.
- Use parent-first transactions. Lock booking rows before transitions and provider counters, invoice before line edits, issuance, settlement, claim or dispute, and use consistent customer and promotion ordering. Callers should explicitly lock the invoice before editing lines or claiming warranties to avoid child-first row locks. Retry deadlocks by restarting the whole transaction. Revoke direct writes to derived ledgers, counters and decision fields from untrusted clients. Protected data remains subject to server-level authorization.

## Verification log

MySQL Community 8.4.13, offline initialization only. Before changes, the Phase 4 regression and synthetic lock-zero, lock-null and altered-checksum controls passed. A separate V011 installation and replay passed the new guards. During development a local payment-method variable inherited the server default collation, which collided with the schema. V012 declares its collation explicitly. Two fresh final cumulative installations each passed 184 expected rejections (122 historic, 9 booking guards, 53 financial) and additional positive checks.

| Test source | Main coverage |
|---|---|
| tests-guards.sql | Three independent eligibility failures, all five wrong technician actions, outsider cancellation, participant cancellations, scheduled hold, history and counter rollback |
| tests-phase5.sql, gh_test_bills | Completed ownership, duplicate invoice, line bounds, immutable snapshots, exact rounding, promotion eligibility and uniqueness, no partial issue, review eligibility, aggregate rollback |
| tests-phase5.sql, gh_test_ledger | Decline and settlement rollback, mismatched digest and amount, duplicates, protected journals, cash and InstaPay simulation, free settlement, dispute and refund integrity, warranty and earnings reconciliation |
| tests-phase5.sql, gh_test_expiry | Advance only the disposable session clock 15 days, reject late claim and roll back the financial fixtures |

No connected multi-client contention, load benchmark, actor authentication or live financial integration was tested. No later migrations are included.

## Physical dictionary and indexes

The following extracts show every new column, type, key, check, index and view. Tables explicitly use InnoDB, utf8mb4 and utf8mb4_unicode_ci in the executable files. Use emit.sh only.

```sql
CREATE TABLE promotions (
  promotion_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code VARBINARY(64) NOT NULL UNIQUE,
  eligibility_type ENUM('first_booking','once_per_user') NOT NULL,
  discount_value DECIMAL(10,2) NOT NULL,
  starts_at DATETIME(6) NOT NULL,
  ends_at DATETIME(6) NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  CHECK (discount_value>0 AND ends_at>starts_at AND is_active IN (0,1) AND OCTET_LENGTH(code)>0)
);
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
);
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
);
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
);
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
);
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
);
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
);
CREATE TABLE provider_earnings_ledger (
  transaction_id BIGINT UNSIGNED PRIMARY KEY,
  invoice_id BIGINT UNSIGNED NOT NULL,
  provider_id BIGINT UNSIGNED NOT NULL,
  signed_amount DECIMAL(10,2) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  INDEX(provider_id,created_at),
  FOREIGN KEY(invoice_id,transaction_id) REFERENCES payment_transactions(invoice_id,transaction_id),
  FOREIGN KEY(provider_id) REFERENCES service_providers(provider_id)
);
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
);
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
```
