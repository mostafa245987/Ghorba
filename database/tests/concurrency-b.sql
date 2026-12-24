SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone='+00:00';
SET @safe=IF(DATABASE()='ghorba_test_a' AND EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي')
  AND (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)=17,1,(SELECT 1 UNION ALL SELECT 2));
SET @ready=IF(IS_USED_LOCK('ghorba_test_a.moderation_ready') IS NOT NULL,1,(SELECT 1 UNION ALL SELECT 2));
SET SESSION innodb_lock_wait_timeout=40;
START TRANSACTION;
UPDATE moderation_reports SET status='under_review',reviewed_by_admin_id=3 WHERE report_id=8800 AND status='open';
SET @changed=ROW_COUNT();
COMMIT;
SET @ok=IF(@changed=0 AND (SELECT COUNT(*) FROM moderation_audit_logs WHERE report_id=8800 AND action_type='report_review')=1,1,(SELECT 1 UNION ALL SELECT 2));
SELECT @changed AS expected_zero, @ok AS expected_one;
