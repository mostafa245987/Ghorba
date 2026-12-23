SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone='+00:00';
SET @safe=IF(DATABASE()='ghorba_test_a' AND EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي')
  AND (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)=17,1,(SELECT 1 UNION ALL SELECT 2));
INSERT INTO moderation_reports(report_id,reporter_user_id,post_id,category,description)
  VALUES(8800,1,1,'تجربة','اختبار التزامن');
START TRANSACTION;
UPDATE moderation_reports SET status='under_review',reviewed_by_admin_id=3 WHERE report_id=8800 AND status='open';
SET @held=IF(GET_LOCK('ghorba_test_a.moderation_ready',1)=1,1,(SELECT 1 UNION ALL SELECT 2));
SELECT 'Start session B now' AS instruction;
DO SLEEP(20);
COMMIT;
DO RELEASE_LOCK('ghorba_test_a.moderation_ready');
