SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,NO_ZERO_DATE,NO_ZERO_IN_DATE';
SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);
DELIMITER $$
CREATE PROCEDURE gh_apply_008()
run: BEGIN
  IF COALESCE(@locked,0)<>1 OR @@autocommit<>1 OR @migration_sha IS NULL OR OCTET_LENGTH(@migration_sha)<>32 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Missing lock, autocommit or file checksum';
  END IF;

  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no=8 AND applied_at IS NOT NULL AND body_sha256=@migration_sha) THEN
    LEAVE run;
  END IF;
  IF EXISTS(SELECT 1 FROM schema_migrations WHERE version_no>=8 OR applied_at IS NULL) OR
    (SELECT COUNT(*) FROM schema_migrations)<>7 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Dirty migration, checksum mismatch or invalid order';
  END IF;
  INSERT INTO schema_migrations(version_no,body_sha256) VALUES(8,@migration_sha);
CREATE TABLE community_posts (
  post_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  governorate_id BIGINT UNSIGNED NOT NULL,
  neighborhood_id BIGINT UNSIGNED NOT NULL,
  topic_tag VARCHAR(64) NOT NULL,
  title_ar VARCHAR(180) NOT NULL,
  body_ar TEXT NOT NULL,
  search_ar MEDIUMTEXT GENERATED ALWAYS AS (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CONCAT(topic_tag,' ',title_ar,' ',body_ar),'أ','ا'),'إ','ا'),'آ','ا'),'ـ',''),'ً',''),'ٌ',''),'ٍ',''),'َ',''),'ُ',''),'ِ',''),'ّ',''),'ْ','')) STORED,
  is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
  status ENUM('active','hidden','deleted') NOT NULL DEFAULT 'active',
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  INDEX neighborhood_feed(governorate_id,neighborhood_id,status,is_pinned DESC,created_at DESC,post_id DESC),
  INDEX author_posts(user_id,created_at,post_id),
  FULLTEXT INDEX post_words(search_ar),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(governorate_id,neighborhood_id) REFERENCES neighborhoods(governorate_id,neighborhood_id),
  CHECK (is_pinned IN (0,1) AND (is_pinned=0 OR status='active')),
  CHECK (REGEXP_LIKE(topic_tag,'[^[:space:]]') AND REGEXP_LIKE(title_ar,'[^[:space:]]') AND REGEXP_LIKE(body_ar,'[^[:space:]]'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE community_answers (
  answer_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  post_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  body_ar TEXT NOT NULL,
  search_ar TEXT GENERATED ALWAYS AS (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(body_ar,'أ','ا'),'إ','ا'),'آ','ا'),'ـ',''),'ً',''),'ٌ',''),'ٍ',''),'َ',''),'ُ',''),'ِ',''),'ّ',''),'ْ','')) STORED,
  status ENUM('active','hidden','deleted') NOT NULL DEFAULT 'active',
  is_verified_local_best BOOLEAN NOT NULL DEFAULT FALSE,
  best_for_post BIGINT UNSIGNED GENERATED ALWAYS AS (IF(is_verified_local_best=1,post_id,NULL)) STORED,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  UNIQUE(best_for_post),
  INDEX post_thread(post_id,status,created_at,answer_id),
  INDEX author_answers(user_id,created_at,answer_id),
  FULLTEXT INDEX answer_words(search_ar),
  FOREIGN KEY(post_id) REFERENCES community_posts(post_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  CHECK (is_verified_local_best IN (0,1) AND (is_verified_local_best=0 OR status='active')),
  CHECK (REGEXP_LIKE(body_ar,'[^[:space:]]'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE post_votes (
  user_id BIGINT UNSIGNED NOT NULL,
  post_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY(user_id,post_id),
  INDEX target_voters(post_id,user_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(post_id) REFERENCES community_posts(post_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE answer_votes (
  user_id BIGINT UNSIGNED NOT NULL,
  answer_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY(user_id,answer_id),
  INDEX target_voters(answer_id,user_id),
  FOREIGN KEY(user_id) REFERENCES users(user_id),
  FOREIGN KEY(answer_id) REFERENCES community_answers(answer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE SQL SECURITY INVOKER VIEW visible_community_posts AS
SELECT p.post_id,p.user_id,p.governorate_id,p.neighborhood_id,p.topic_tag,p.title_ar,p.body_ar,p.is_pinned,p.created_at,p.updated_at,
  (SELECT COUNT(*) FROM post_votes v WHERE v.post_id=p.post_id) AS upvotes_count,
  (SELECT COUNT(*) FROM community_answers a WHERE a.post_id=p.post_id AND a.status='active') AS answers_count
FROM community_posts p WHERE p.status='active';
CREATE SQL SECURITY INVOKER VIEW visible_community_answers AS
SELECT a.answer_id,a.post_id,a.user_id,a.body_ar,a.is_verified_local_best,a.created_at,a.updated_at,p.governorate_id,p.neighborhood_id,
  (SELECT COUNT(*) FROM answer_votes v WHERE v.answer_id=a.answer_id) AS upvotes_count
FROM community_answers a JOIN community_posts p ON p.post_id=a.post_id
WHERE a.status='active' AND p.status='active';
  UPDATE schema_migrations SET applied_at=CURRENT_TIMESTAMP(6) WHERE version_no=8;
END$$
DELIMITER ;
CALL gh_apply_008();
DROP PROCEDURE gh_apply_008;
SET @migration_sha=NULL;
DO RELEASE_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)));
