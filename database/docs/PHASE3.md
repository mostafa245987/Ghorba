# Phase 3 • Neighborhood community

> Historical phase notes. Run commands from the database directory; see [current folder layout](../README.md#folder-layout), [ERD](../erd/Ghorba.drawio), and [SQL tests](../tests/).

Database-only V008 follows Phase 2 commit 5f2f142092bb1f69c8efcb2a8ae33807703ab178. V001–V007 and their SQL tests are unchanged. No later migrations are included. The cumulative schema now comprises 28 tables, 39 foreign keys and two views. The sixth page of Ghorba.drawio adds the eight community foreign keys. Users and neighborhoods are shown there as abbreviated references.

## Relationships and dictionary

```mermaid
erDiagram
  USERS ||--o{ COMMUNITY_POSTS : authors
  NEIGHBORHOODS ||--o{ COMMUNITY_POSTS : hosts
  COMMUNITY_POSTS ||--o{ COMMUNITY_ANSWERS : receives
  USERS ||--o{ COMMUNITY_ANSWERS : authors
  USERS ||--o{ POST_VOTES : casts
  USERS ||--o{ ANSWER_VOTES : casts
  COMMUNITY_POSTS ||--o{ POST_VOTES : receives
  COMMUNITY_ANSWERS ||--o{ ANSWER_VOTES : receives
```

- **community_posts** identifies an author and a valid governorate/neighborhood pair. The board is independent of the author’s current home so moves do not relocate old posts. The feed index matches the locality filter, visible status and descending pinned/time/ID order. Unpin a post in the same update that hides or soft-deletes it.
- **community_answers** inherits locality through its parent post. A nullable generated unique key permits at most one verified best answer per post. Clear the flag when hiding or deleting that answer. A hidden parent suppresses all children without rewriting their individual states.
- **post_votes and answer_votes** use separate user/target primary keys. IDs may coincide across target types. Reverse indexes support counts. Physical deletion of referenced parents is restricted. Soft deletion retains votes. The SQL permits self-votes and records valid actor references. Future policy must authorize any vote or content change.
- **visible_community_posts and visible_community_answers** use invoker privileges. Live counts come from indexed rows in the current transaction snapshot. Active answers alone contribute to answers_count. Votes are counted per target regardless of subsequent voter status. No independent counters or refresh jobs exist. Views help filter content but do not prevent direct table access.
- **Arabic search** uses stored generated projections on posts and answers. Preserve original utf8mb4 text. Fold أ إ آ to ا and remove tatweel and common vowel marks. Apply identical normalization to search input. MySQL token size and stopword limits still apply.
- **Boundaries** An owner FK does not identify the caller. Future authorization controls neighborhood eligibility, authenticated ownership, status changes, pinning, best-answer decisions, permitted voting targets and administrative actions. No moderation workflow or backend is included.

## Read examples

The literals here match the disposable fixture. Limit both result sets to the selected neighborhood. Read through the views to exclude hidden and deleted content, including active answers on an invisible parent.

```sql
SELECT post_id,title_ar,upvotes_count,answers_count
FROM visible_community_posts
WHERE governorate_id=1 AND neighborhood_id=1
ORDER BY is_pinned DESC,created_at DESC,post_id DESC LIMIT 20;

SELECT answer_id,body_ar,upvotes_count
FROM visible_community_answers
WHERE governorate_id=1 AND neighborhood_id=1 AND post_id=1
ORDER BY created_at,answer_id LIMIT 20;

SELECT v.post_id,v.title_ar
FROM community_posts p JOIN visible_community_posts v USING(post_id)
WHERE v.governorate_id=1 AND v.neighborhood_id=1
  AND MATCH(p.search_ar) AGAINST('+مكتبة' IN BOOLEAN MODE);
```

## Test ledger

Run from database/ using the offline setup in README.md. Use separate disposable directories. The full check mode builds on the synthetic records left by Phase 2 and commits its own fixtures so InnoDB FULLTEXT can read them. It does not run against an existing application schema.

```bash
bash scripts/offline.sh apply lock-zero lock-null checksum phase2 phase2
bash scripts/offline.sh check check
```

MySQL 8.4.13 offline initialization passed schema-only installation, both simulated lock failures (1242), checksum rejection (1644), two independent Phase 2 runs and two fresh cumulative runs. Each cumulative run verified unchanged migration timestamps and 77 expected SQL rejections (23 foundation + 31 directory + 23 community). Positive controls exercised five posts and six answers, emoji preservation, normalized Arabic text, two full-text lookups after commit, filtering by locality and visibility, zero counts, vote removal, answer hiding and parent hiding. A matching post from a different neighborhood is deliberately excluded. No concurrent sessions, load benchmarks, connected API or actor authorization tests ran.

| Case | Expected error | Rejected statement |
|---|---:|---|
| 1 | 1452 | `UPDATE community_posts SET neighborhood_id=2 WHERE post_id=1` |
| 2 | 1452 | `UPDATE community_posts SET governorate_id=99 WHERE post_id=1` |
| 3 | 1452 | `UPDATE community_posts SET user_id=99 WHERE post_id=1` |
| 4 | 1452 | `UPDATE community_answers SET user_id=99 WHERE answer_id=1` |
| 5 | 1452 | `UPDATE community_answers SET post_id=99 WHERE answer_id=1` |
| 6 | 1452 | `INSERT INTO post_votes(user_id,post_id) VALUES(1,99)` |
| 7 | 1452 | `INSERT INTO answer_votes(user_id,answer_id) VALUES(1,99)` |
| 8 | 1452 | `INSERT INTO post_votes(user_id,post_id) VALUES(99,1)` |
| 9 | 1452 | `INSERT INTO answer_votes(user_id,answer_id) VALUES(99,1)` |
| 10 | 1062 | `INSERT INTO post_votes(user_id,post_id) VALUES(1,1)` |
| 11 | 1062 | `INSERT INTO answer_votes(user_id,answer_id) VALUES(1,1)` |
| 12 | 1265 | `UPDATE community_posts SET status='archived' WHERE post_id=4` |
| 13 | 1265 | `UPDATE community_answers SET status='unknown' WHERE answer_id=6` |
| 14 | 3819 | `UPDATE community_posts SET title_ar='' WHERE post_id=1` |
| 15 | 3819 | `UPDATE community_posts SET topic_tag='   ' WHERE post_id=1` |
| 16 | 3819 | `UPDATE community_posts SET body_ar=CHAR(9,10) WHERE post_id=1` |
| 17 | 3819 | `UPDATE community_answers SET body_ar='   ' WHERE answer_id=1` |
| 18 | 3819 | `UPDATE community_posts SET is_pinned=2 WHERE post_id=1` |
| 19 | 3819 | `UPDATE community_posts SET is_pinned=1 WHERE post_id=2` |
| 20 | 3819 | `UPDATE community_answers SET is_verified_local_best=1 WHERE answer_id=2` |
| 21 | 1062 | `UPDATE community_answers SET is_verified_local_best=1 WHERE answer_id=6` |
| 22 | 1451 | `DELETE FROM community_posts WHERE post_id=1` |
| 23 | 1451 | `DELETE FROM community_answers WHERE answer_id=1` |

## Exact definitions

Reference only. Apply through emit.sh to keep checksum and lock protection.

```sql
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
```
