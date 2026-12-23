const crypto = require('crypto');
const SupportRequest = require('../models/SupportRequest');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { sendSuccess } = require('../utils/response');
const { ROLES, SUPPORT_STATUSES } = require('../utils/constants');
const { findOrderByIdentifier, assertOrderAccess } = require('../services/order.service');
const { notifyOrderParticipants } = require('../services/notification.service');

const generateTicketNumber = () => `SUP-${crypto.randomInt(10000, 99999)}`;

/**
 * POST /api/orders/:id/support
 */
const createSupportRequest = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  assertOrderAccess(order, req.user);

  const { category = 'other', subject, description, priority = 'high' } = req.body;

  const supportRequest = await SupportRequest.create({
    ticketNumber: generateTicketNumber(),
    order: order._id,
    customer: order.customer?._id || order.customer,
    neighborhood: order.customerAddress?.neighborhood || 'المعادي',
    category,
    subject,
    description,
    priority,
    status: SUPPORT_STATUSES.OPEN,
  });

  notifyOrderParticipants(order, {
    event: 'support:created',
    type: 'SUPPORT_REQUEST_CREATED',
    titleAr: 'تم استلام طلب الدعم',
    bodyAr: `تم فتح تذكرة رقم ${supportRequest.ticketNumber} وسيتواصل معك مشرف دعم حي ${supportRequest.neighborhood}.`,
    extra: { ticketNumber: supportRequest.ticketNumber, supportRequestId: supportRequest._id },
  });

  return sendSuccess(
    res,
    201,
    'تم إرسال طلب الدعم بنجاح وسيتواصل معك المشرف فوراً / Support request created',
    supportRequest
  );
});

/**
 * GET /api/orders/:id/support
 */
const getOrderSupportRequests = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  assertOrderAccess(order, req.user);

  const requests = await SupportRequest.find({ order: order._id })
    .sort({ createdAt: -1 })
    .populate('assignedAgent', 'fullName phone role');

  return sendSuccess(res, 200, 'تم جلب طلبات الدعم / Support requests retrieved', requests);
});

/**
 * GET /api/support/:requestId
 */
const getSupportRequestById = asyncHandler(async (req, res) => {
  const request = await SupportRequest.findById(req.params.requestId)
    .populate('order', 'orderNumber status customerAddress')
    .populate('assignedAgent', 'fullName phone role');

  if (!request) {
    throw new ApiError(404, 'طلب الدعم غير موجود / Support request not found', {
      code: 'SUPPORT_REQUEST_NOT_FOUND',
    });
  }

  const isOwner = request.customer.toString() === req.user._id.toString();
  const isStaff = [ROLES.SUPPORT, ROLES.ADMIN].includes(req.user.role);
  if (!isOwner && !isStaff) {
    throw new ApiError(403, 'غير مصرح لك بعرض طلب الدعم هذا / Access denied', {
      code: 'SUPPORT_ACCESS_DENIED',
    });
  }

  return sendSuccess(res, 200, 'تم جلب حالة طلب الدعم / Support request retrieved', request);
});

/**
 * PATCH /api/support/:requestId
 * Support / admin only.
 */
const updateSupportRequestStatus = asyncHandler(async (req, res) => {
  const request = await SupportRequest.findById(req.params.requestId);
  if (!request) {
    throw new ApiError(404, 'طلب الدعم غير موجود / Support request not found', {
      code: 'SUPPORT_REQUEST_NOT_FOUND',
    });
  }

  const { status, resolutionNote = '' } = req.body;
  request.status = status;
  request.assignedAgent = request.assignedAgent || req.user._id;
  if (resolutionNote) request.resolutionNote = resolutionNote;
  if (status === SUPPORT_STATUSES.RESOLVED || status === SUPPORT_STATUSES.CLOSED) {
    request.resolvedAt = new Date();
  }

  await request.save();

  return sendSuccess(res, 200, 'تم تحديث حالة طلب الدعم / Support request updated', request);
});

module.exports = {
  createSupportRequest,
  getOrderSupportRequests,
  getSupportRequestById,
  updateSupportRequestStatus,
};
