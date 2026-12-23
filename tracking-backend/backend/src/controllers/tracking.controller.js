const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { sendSuccess } = require('../utils/response');
const { ROLES, ORDER_STATUSES } = require('../utils/constants');
const { findOrderByIdentifier, assertOrderAccess } = require('../services/order.service');
const { buildTrackingPayload, updateOrderTechnicianLocation } = require('../services/tracking.service');
const { emitToOrder } = require('../services/notification.service');

/**
 * GET /api/orders/:id/tracking
 * Authorized participants receive live technician location, customer location, distance & ETA.
 */
const getOrderTracking = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  assertOrderAccess(order, req.user);

  const payload = buildTrackingPayload(order);
  return sendSuccess(res, 200, 'تم تحديث موقع الفني المباشر / Tracking info retrieved', payload);
});

/**
 * PATCH /api/orders/:id/tracking/location
 * Assigned technician (or admin) pushes GPS coordinates; server persists, recalculates distance/ETA,
 * and broadcasts `tracking:updated` to the order room via Socket.IO.
 */
const updateTechnicianLocation = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  assertOrderAccess(order, req.user, { allowedRoles: [ROLES.TECHNICIAN, ROLES.ADMIN] });

  if (order.status === ORDER_STATUSES.CANCELLED || order.status === ORDER_STATUSES.COMPLETED) {
    throw new ApiError(
      409,
      'لا يمكن تحديث الموقع لطلب مكتمل أو ملغى / Cannot update location for a completed or cancelled order',
      { code: 'TRACKING_INACTIVE' }
    );
  }

  const { lat, lng } = req.body;
  const payload = await updateOrderTechnicianLocation(order, lat, lng);

  emitToOrder(order._id, 'tracking:updated', payload);

  return sendSuccess(res, 200, 'تم تحديث موقع الفني بنجاح / Location updated', payload);
});

module.exports = { getOrderTracking, updateTechnicianLocation };
