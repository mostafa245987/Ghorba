DELIMITER $$
CREATE PROCEDURE gh_verify_community()
BEGIN
  DECLARE caught BOOLEAN DEFAULT FALSE;
  IF DATABASE() NOT IN ('ghorba_test_a','ghorba_test_b') OR EXISTS(SELECT 1 FROM community_posts) OR
    NOT EXISTS(SELECT 1 FROM users WHERE user_id=1 AND full_name='مستخدم تجريبي') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Only for fresh synthetic Phase 2 fixtures';
  END IF;
  IF (SELECT COUNT(*) FROM schema_migrations WHERE applied_at IS NOT NULL)<>8 OR NOT (@first <=> (SELECT GROUP_CONCAT(applied_at ORDER BY version_no) FROM schema_migrations)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Community migration replay failed';
  END IF;
  START TRANSACTION;
  INSERT INTO community_posts(post_id,user_id,governorate_id,neighborhood_id,topic_tag,title_ar,body_ar,is_pinned,status) VALUES
    (1,1,1,1,'تعليم','أقرب مَكْتَبـة','أين أجد الكتب؟ 📚',1,'active'),
    (2,1,1,1,'تعليم','مكتبة مخفية','اختبار',0,'hidden'),
    (3,1,1,1,'تعليم','مكتبة محذوفة','اختبار',0,'deleted'),
    (4,2,1,1,'نقل','المواصلات','أين المحطة؟',0,'active'),
    (5,1,2,2,'تعليم','مكتبة الدقي','اختبار',0,'active');
  INSERT INTO community_answers(answer_id,post_id,user_id,body_ar,status,is_verified_local_best) VALUES
    (1,1,2,'بجوار المَـدرسة','active',1),
    (2,1,2,'المدرسة','hidden',0),
    (3,1,2,'المدرسة','deleted',0),
    (4,2,2,'المدرسة','active',0),
    (5,3,2,'المدرسة','active',0),
    (6,1,1,'شكراً','active',0);
  INSERT INTO post_votes(user_id,post_id) VALUES(1,1),(2,1);
  INSERT INTO answer_votes(user_id,answer_id) VALUES(1,1);
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE community_posts SET neighborhood_id=2 WHERE post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 1'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE community_posts SET governorate_id=99 WHERE post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 2'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE community_posts SET user_id=99 WHERE post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 3'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE community_answers SET user_id=99 WHERE answer_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 4'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    UPDATE community_answers SET post_id=99 WHERE answer_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 5'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO post_votes(user_id,post_id) VALUES(1,99);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 6'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO answer_votes(user_id,answer_id) VALUES(1,99);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 7'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO post_votes(user_id,post_id) VALUES(99,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 8'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1452 SET caught=TRUE;
    INSERT INTO answer_votes(user_id,answer_id) VALUES(99,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 9'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO post_votes(user_id,post_id) VALUES(1,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 10'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    INSERT INTO answer_votes(user_id,answer_id) VALUES(1,1);
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 11'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    UPDATE community_posts SET status='archived' WHERE post_id=4;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 12'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1265 SET caught=TRUE;
    UPDATE community_answers SET status='unknown' WHERE answer_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 13'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE community_posts SET title_ar='' WHERE post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 14'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE community_posts SET topic_tag='   ' WHERE post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 15'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE community_posts SET body_ar=CHAR(9,10) WHERE post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 16'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE community_answers SET body_ar='   ' WHERE answer_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 17'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE community_posts SET is_pinned=2 WHERE post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 18'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE community_posts SET is_pinned=1 WHERE post_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 19'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 3819 SET caught=TRUE;
    UPDATE community_answers SET is_verified_local_best=1 WHERE answer_id=2;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 20'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1062 SET caught=TRUE;
    UPDATE community_answers SET is_verified_local_best=1 WHERE answer_id=6;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 21'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1451 SET caught=TRUE;
    DELETE FROM community_posts WHERE post_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 22'; END IF;
  SET caught=FALSE;
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1451 SET caught=TRUE;
    DELETE FROM community_answers WHERE answer_id=1;
  END;
  IF NOT caught THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Expected community rejection 23'; END IF;
  IF (SELECT COUNT(*) FROM visible_community_posts)<>3 OR
    (SELECT COUNT(*) FROM visible_community_answers)<>2 OR
    EXISTS(SELECT 1 FROM visible_community_answers WHERE answer_id NOT IN (1,6)) OR
    NOT EXISTS(SELECT 1 FROM visible_community_posts WHERE post_id=1 AND answers_count=2 AND upvotes_count=2 AND BINARY body_ar=BINARY 'أين أجد الكتب؟ 📚') OR
    NOT EXISTS(SELECT 1 FROM visible_community_answers WHERE answer_id=1 AND upvotes_count=1) OR
    NOT EXISTS(SELECT 1 FROM visible_community_posts WHERE post_id=4 AND upvotes_count=0 AND answers_count=0) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Visibility, counts or utf8mb4 failed';
  END IF;
  DELETE FROM post_votes WHERE user_id=2 AND post_id=1;
  DELETE FROM answer_votes WHERE user_id=1 AND answer_id=1;
  UPDATE community_answers SET status='hidden' WHERE answer_id=6;
  IF NOT EXISTS(SELECT 1 FROM visible_community_posts WHERE post_id=1 AND answers_count=1 AND upvotes_count=1) OR
    NOT EXISTS(SELECT 1 FROM visible_community_answers WHERE answer_id=1 AND upvotes_count=0) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Derived counts stale';
  END IF;
  UPDATE community_posts SET status='hidden',is_pinned=0 WHERE post_id=1;
  IF EXISTS(SELECT 1 FROM visible_community_answers WHERE post_id=1) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Hidden parent leaked';
  END IF;
  UPDATE community_posts SET status='active',is_pinned=1 WHERE post_id=1;
  IF NOT EXISTS(SELECT 1 FROM community_posts WHERE post_id=1 AND BINARY search_ar=BINARY 'تعليم اقرب مكتبة اين اجد الكتب؟ 📚') OR
    NOT EXISTS(SELECT 1 FROM community_answers WHERE answer_id=1 AND BINARY search_ar=BINARY 'بجوار المدرسة') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Normalized Arabic field mismatch';
  END IF;
  COMMIT;
  IF (SELECT COUNT(*) FROM community_posts p JOIN visible_community_posts v USING(post_id)
    WHERE v.governorate_id=1 AND v.neighborhood_id=1 AND MATCH(p.search_ar) AGAINST('+مكتبة' IN BOOLEAN MODE))<>1 OR
    (SELECT COUNT(*) FROM community_answers a JOIN visible_community_answers v USING(answer_id)
    WHERE v.governorate_id=1 AND v.neighborhood_id=1 AND MATCH(a.search_ar) AGAINST('+المدرسة' IN BOOLEAN MODE))<>1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Fulltext or visibility scope failed';
  END IF;
END$$
DELIMITER ;
CALL gh_verify_community();
DROP PROCEDURE gh_verify_community;
