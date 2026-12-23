import { Router } from "express";
import { pool } from "./db.js";
import { requireAuth } from "./auth.js";

const router = Router();
router.use(requireAuth);

const allowedCategories = ["سكن وإيجارات", "صنايعية وفنيين", "أفضل مطاعم"];

// List posts with optional search/category/location filters.
router.get("/posts", async (req, res, next) => {
  try {
    const { search = "", category, district, city } = req.query;
    const values = [req.user.id];
    const conditions = [];

    if (search) {
      values.push(`%${search}%`);
      conditions.push(`(p.title ILIKE $${values.length} OR p.body ILIKE $${values.length})`);
    }
    if (category && category !== "الكل") {
      values.push(category);
      conditions.push(`p.category = $${values.length}`);
    }
    if (district) {
      values.push(district);
      conditions.push(`p.district = $${values.length}`);
    }
    if (city) {
      values.push(city);
      conditions.push(`p.city = $${values.length}`);
    }

    const where = conditions.length ? `WHERE ${conditions.join(" AND ")}` : "";

    const result = await pool.query(
      `SELECT p.*,
        (SELECT COUNT(*)::int FROM community_votes v WHERE v.post_id = p.id) AS upvotes_count,
        (SELECT COUNT(*)::int FROM community_replies r WHERE r.post_id = p.id) AS replies_count,
        EXISTS(SELECT 1 FROM community_votes v WHERE v.post_id = p.id AND v.user_id = $1) AS is_upvoted,
        EXISTS(SELECT 1 FROM community_bookmarks b WHERE b.post_id = p.id AND b.user_id = $1) AS is_bookmarked
       FROM community_posts p
       ${where}
       ORDER BY p.created_at DESC`,
      values
    );

    res.json({ posts: result.rows });
  } catch (error) {
    next(error);
  }
});

// Create a community question/post.
router.post("/posts", async (req, res, next) => {
  try {
    const { category, title, body, district, city } = req.body;

    if (!allowedCategories.includes(category)) {
      return res.status(400).json({ message: "Invalid category" });
    }
    if (!title?.trim()) {
      return res.status(400).json({ message: "Title is required" });
    }
    if (title.length > 200) {
      return res.status(400).json({ message: "Title must be 200 characters or fewer" });
    }

    const result = await pool.query(
      `INSERT INTO community_posts (user_id, category, title, body, district, city)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
      [req.user.id, category, title.trim(), (body || title).trim(), district || null, city || null]
    );

    res.status(201).json({ message: "Post published", post: result.rows[0] });
  } catch (error) {
    next(error);
  }
});

// Get one post and its replies.
router.get("/posts/:id", async (req, res, next) => {
  try {
    const post = await pool.query(
      `SELECT p.*,
        (SELECT COUNT(*)::int FROM community_votes v WHERE v.post_id = p.id) AS upvotes_count,
        (SELECT COUNT(*)::int FROM community_replies r WHERE r.post_id = p.id) AS replies_count,
        EXISTS(SELECT 1 FROM community_votes v WHERE v.post_id = p.id AND v.user_id = $2) AS is_upvoted,
        EXISTS(SELECT 1 FROM community_bookmarks b WHERE b.post_id = p.id AND b.user_id = $2) AS is_bookmarked
       FROM community_posts p WHERE p.id = $1`,
      [req.params.id, req.user.id]
    );

    if (!post.rowCount) return res.status(404).json({ message: "Post not found" });

    const replies = await pool.query(
      "SELECT * FROM community_replies WHERE post_id = $1 ORDER BY created_at ASC",
      [req.params.id]
    );

    res.json({ post: post.rows[0], replies: replies.rows });
  } catch (error) {
    next(error);
  }
});

// Toggle current user's upvote.
router.post("/posts/:id/upvote", async (req, res, next) => {
  try {
    const post = await pool.query("SELECT id FROM community_posts WHERE id = $1", [req.params.id]);
    if (!post.rowCount) return res.status(404).json({ message: "Post not found" });

    const existing = await pool.query(
      "DELETE FROM community_votes WHERE user_id = $1 AND post_id = $2 RETURNING post_id",
      [req.user.id, req.params.id]
    );

    let isUpvoted = false;
    if (!existing.rowCount) {
      await pool.query(
        "INSERT INTO community_votes (user_id, post_id) VALUES ($1,$2) ON CONFLICT DO NOTHING",
        [req.user.id, req.params.id]
      );
      isUpvoted = true;
    }

    const count = await pool.query(
      "SELECT COUNT(*)::int AS count FROM community_votes WHERE post_id = $1",
      [req.params.id]
    );

    res.json({ isUpvoted, upvotesCount: count.rows[0].count });
  } catch (error) {
    next(error);
  }
});

// Get replies for a post.
router.get("/posts/:id/replies", async (req, res, next) => {
  try {
    const result = await pool.query(
      "SELECT * FROM community_replies WHERE post_id = $1 ORDER BY created_at ASC",
      [req.params.id]
    );
    res.json({ replies: result.rows });
  } catch (error) {
    next(error);
  }
});

// Add a reply.
router.post("/posts/:id/replies", async (req, res, next) => {
  try {
    const body = req.body.body?.trim();
    if (!body) return res.status(400).json({ message: "Reply body is required" });

    const post = await pool.query("SELECT id FROM community_posts WHERE id = $1", [req.params.id]);
    if (!post.rowCount) return res.status(404).json({ message: "Post not found" });

    const result = await pool.query(
      "INSERT INTO community_replies (post_id, user_id, body) VALUES ($1,$2,$3) RETURNING *",
      [req.params.id, req.user.id, body]
    );

    res.status(201).json({ reply: result.rows[0] });
  } catch (error) {
    next(error);
  }
});

// List the signed-in user's bookmarked posts.
router.get("/bookmarks", async (req, res, next) => {
  try {
    const result = await pool.query(
      `SELECT p.* FROM community_posts p
       JOIN community_bookmarks b ON b.post_id = p.id
       WHERE b.user_id = $1 ORDER BY b.created_at DESC`,
      [req.user.id]
    );
    res.json({ posts: result.rows });
  } catch (error) {
    next(error);
  }
});

// Toggle bookmark.
router.post("/posts/:id/bookmark", async (req, res, next) => {
  try {
    const post = await pool.query("SELECT id FROM community_posts WHERE id = $1", [req.params.id]);
    if (!post.rowCount) return res.status(404).json({ message: "Post not found" });

    const existing = await pool.query(
      "DELETE FROM community_bookmarks WHERE user_id = $1 AND post_id = $2 RETURNING post_id",
      [req.user.id, req.params.id]
    );

    let isBookmarked = false;
    if (!existing.rowCount) {
      await pool.query(
        "INSERT INTO community_bookmarks (user_id, post_id) VALUES ($1,$2) ON CONFLICT DO NOTHING",
        [req.user.id, req.params.id]
      );
      isBookmarked = true;
    }

    res.json({ isBookmarked });
  } catch (error) {
    next(error);
  }
});

export default router;
