import { Router } from "express";
import { pool } from "./db.js";
import { requireAuth } from "./auth.js";

const router = Router();
router.use(requireAuth);

// Create a booking request.
router.post("/", async (req, res, next) => {
  try {
    const {
      technicianId,
      problemCategory,
      description = "",
      photoUrl = null,
      timingMode,
      requestedDay = null,
      timeSlot = null,
      address
    } = req.body;

    if (!problemCategory || !address?.title || !address?.details) {
      return res.status(400).json({
        message: "problemCategory, address.title and address.details are required"
      });
    }

    if (typeof description !== "string" || description.length > 200) {
      return res.status(400).json({ message: "Description must be 200 characters or fewer" });
    }

    if (!["emergency", "scheduled"].includes(timingMode)) {
      return res.status(400).json({ message: "timingMode must be emergency or scheduled" });
    }

    if (timingMode === "scheduled" && (!requestedDay || !timeSlot)) {
      return res.status(400).json({
        message: "requestedDay and timeSlot are required for scheduled bookings"
      });
    }

    const result = await pool.query(
      `INSERT INTO bookings
       (user_id, technician_id, problem_category, description, photo_url,
        timing_mode, requested_day, time_slot, address_title, address_details,
        address_note, inspection_fee)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,50)
       RETURNING *`,
      [
        req.user.id,
        technicianId || null,
        problemCategory,
        description,
        photoUrl,
        timingMode,
        timingMode === "scheduled" ? requestedDay : null,
        timingMode === "scheduled" ? timeSlot : null,
        address.title,
        address.details,
        address.note || null
      ]
    );

    res.status(201).json({ message: "Booking created", booking: result.rows[0] });
  } catch (error) {
    next(error);
  }
});

// Get the signed-in user's bookings.
router.get("/my", async (req, res, next) => {
  try {
    const result = await pool.query(
      "SELECT * FROM bookings WHERE user_id = $1 ORDER BY created_at DESC",
      [req.user.id]
    );
    res.json({ bookings: result.rows });
  } catch (error) {
    next(error);
  }
});

// Get one booking belonging to the signed-in user.
router.get("/:id", async (req, res, next) => {
  try {
    const result = await pool.query(
      "SELECT * FROM bookings WHERE id = $1 AND user_id = $2",
      [req.params.id, req.user.id]
    );

    if (!result.rowCount) return res.status(404).json({ message: "Booking not found" });
    res.json({ booking: result.rows[0] });
  } catch (error) {
    next(error);
  }
});

// Update booking details while it is still pending.
router.patch("/:id", async (req, res, next) => {
  try {
    const current = await pool.query(
      "SELECT * FROM bookings WHERE id = $1 AND user_id = $2",
      [req.params.id, req.user.id]
    );

    if (!current.rowCount) return res.status(404).json({ message: "Booking not found" });
    if (current.rows[0].status !== "pending") {
      return res.status(409).json({ message: "Only pending bookings can be edited" });
    }

    const old = current.rows[0];
    const address = req.body.address || {};

    const result = await pool.query(
      `UPDATE bookings SET
        problem_category = $1,
        description = $2,
        timing_mode = $3,
        requested_day = $4,
        time_slot = $5,
        address_title = $6,
        address_details = $7,
        address_note = $8,
        updated_at = NOW()
       WHERE id = $9 AND user_id = $10
       RETURNING *`,
      [
        req.body.problemCategory ?? old.problem_category,
        req.body.description ?? old.description,
        req.body.timingMode ?? old.timing_mode,
        req.body.requestedDay ?? old.requested_day,
        req.body.timeSlot ?? old.time_slot,
        address.title ?? old.address_title,
        address.details ?? old.address_details,
        address.note ?? old.address_note,
        req.params.id,
        req.user.id
      ]
    );

    res.json({ booking: result.rows[0] });
  } catch (error) {
    next(error);
  }
});

// Cancel a booking.
router.patch("/:id/cancel", async (req, res, next) => {
  try {
    const result = await pool.query(
      `UPDATE bookings SET status = 'cancelled', updated_at = NOW()
       WHERE id = $1 AND user_id = $2 AND status = 'pending'
       RETURNING *`,
      [req.params.id, req.user.id]
    );

    if (!result.rowCount) {
      return res.status(404).json({ message: "Pending booking not found" });
    }

    res.json({ message: "Booking cancelled", booking: result.rows[0] });
  } catch (error) {
    next(error);
  }
});

export default router;
