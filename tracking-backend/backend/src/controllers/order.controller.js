const Order = require('../models/Order');
const Technician = require('../models/Technician');
const Message = require('../models/Message');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { sendSuccess } = require('../utils/response');
const { env } = require('../config/env');
const { generateSecurityCode } = require('../utils/securityCode');
const {
  ROLES,
  ORDER_STATUSES,
  ALLOWED_STATUS_TRANSITIONS,
  CANCELLABLE_STATUSES,
  STAGE_METADATA,
} = require('../utils/constants');
const { computeTrackingMetrics } = require('../services/distance.service');
const {
  findOrderByIdentifier,
  assertOrderAccess,
  buildOrderSteps,
  formatOrderSummary,
  formatArabicTime,
  recalculateInvoice,
} = require('../services/order.service');
const { notifyOrderParticipants } = require('../services/notification.service');

const generateOrderNumber = async () => {
  for (let i = 0; i < 10; i += 1) {
    const candidate = String(Math.floor(1000 + Math.random() * 9000));
    const exists = await Order.exists({ orderNumber: candidate });
    if (!exists) return candidate;
  }
  return String(Date.now()).slice(-6);
};

const listMyOrders = asyncHandler(async (req, res) => {
  const page = Number(req.query.page) || 1;
  const limit = Number(req.query.limit) || 20;
  const skip = (page - 1) * limit;

  let filter = {};
  if (req.user.role === ROLES.CUSTOMER) {
    filter = { customer: req.user._id };
  } else if (req.user.role === ROLES.TECHNICIAN) {
    const tech = await Technician.findOne({ user: req.user._id });
    if (!tech) {
      return sendSuccess(res, 200, 'قائمة الطلبات', [], { page, limit, total: 0, totalPages: 0 });
    }
    filter = { technician: tech._id };
  }

  if (req.query.status && Object.values(ORDER_STATUSES).includes(req.query.status)) {
    filter.status = req.query.status;
  }

  const [orders, total] = await Promise.all([
    Order.find(filter)
      .sort({ createdAt: -1 })
      .skip(skip)
      .limit(limit)
      .populate('customer', 'fullName email phone avatarUrl')
      .populate({
        path: 'technician',
        populate: { path: 'user', select: 'fullName email phone avatarUrl' },
      }),
    Order.countDocuments(filter),
  ]);

  const data = orders.map((order) =>
    formatOrderSummary(order, {
      participantRole: req.user.role,
      includeSecurityCode: false,
    })
  );

  return sendSuccess(res, 200, 'تم جلب الطلبات بنجاح / Orders retrieved', data, {
    page,
    limit,
    total,
    totalPages: Math.ceil(total / limit),
  });
});

const createOrder = asyncHandler(async (req, res) => {
  const {
    technicianId,
    serviceCategory = 'سباكة وكهرباء',
    orderType = 'emergency',
    issueDescription = '',
    customerAddress = {},
    customerLocation,
  } = req.body;

  const technician = await Technician.findById(technicianId).populate('user', 'fullName email phone');
  if (!technician) {
    throw new ApiError(404, 'الفني غير موجود / Technician not found', { code: 'TECHNICIAN_NOT_FOUND' });
  }

  const custCoords = [Number(customerLocation.lng), Number(customerLocation.lat)];
  const techCoords = technician.currentLocation?.coordinates || custCoords;
  const metrics = computeTrackingMetrics(techCoords, custCoords);
  const now = new Date();

  const orderNumber = await generateOrderNumber();
  const neighborhood = customerAddress.neighborhood || technician.neighborhood || 'المعادي';

  const order = new Order({
    orderNumber,
    customer: req.user._id,
    technician: technician._id,
    serviceCategory,
    orderType,
    orderTypeLabel: orderType === 'emergency' ? 'طلب صيانة طارئة' : 'طلب صيانة مجدول',
    issueDescription,
    status: ORDER_STATUSES.CONFIRMED,
    securityCode: generateSecurityCode(),
    customerAddress: {
      label: customerAddress.label || 'ش 10',
      street: customerAddress.street || 'شارع 10',
      neighborhood,
      city: customerAddress.city || 'القاهرة',
      building: customerAddress.building || '',
      apartment: customerAddress.apartment || '',
      notes: customerAddress.notes || '',
    },
    customerLocation: { type: 'Point', coordinates: custCoords },
    technicianLocation: { type: 'Point', coordinates: techCoords },
    technicianLocationUpdatedAt: now,
    distanceMeters: metrics.distanceMeters,
    etaMinutes: metrics.etaMinutes,
    estimatedArrivalAt: metrics.estimatedArrivalAt,
    pricing: {
      inspectionFeeEgp: env.defaultInspectionFeeEgp,
      inspectionFeeDeductedOnRepair: true,
    },
    warranty: {
      durationDays: env.defaultWarrantyDays,
      labelAr: `ضمان ${env.defaultWarrantyDays} يوم`,
    },
    supportSupervisor: {
      areaLabelAr: `مشرف دعم حي ${neighborhood} جاهز للتواصل فوراً.`,
      isOnline: true,
    },
  });

  order.appendTimelineEvent(ORDER_STATUSES.CONFIRMED, {
    badgeText: formatArabicTime(now),
    updatedBy: req.user._id,
    timestamp: now,
  });

  await order.save();

  const hydrated = await findOrderByIdentifier(order._id, { includeSecurityCode: true });
  return sendSuccess(
    res,
    201,
    'تم إنشاء الطلب بنجاح / Order created successfully',
    formatOrderSummary(hydrated, { participantRole: ROLES.CUSTOMER, includeSecurityCode: true })
  );
});

const getOrderById = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id, { includeSecurityCode: true });
  const participantRole = assertOrderAccess(order, req.user);

  // Only the authenticated customer who owns this order receives the security code.
  const canViewSecurityCode = participantRole === ROLES.CUSTOMER;

  const [messagesCount, unreadCount, lastMessage] = await Promise.all([
    Message.countDocuments({ order: order._id }),
    Message.countDocuments({ order: order._id, receiver: req.user._id, readAt: null }),
    Message.findOne({ order: order._id }).sort({ createdAt: -1 }).lean(),
  ]);

  const summary = formatOrderSummary(order, {
    participantRole,
    includeSecurityCode: canViewSecurityCode,
  });

  return sendSuccess(res, 200, 'تم جلب تفاصيل الطلب بنجاح / Order retrieved', {
    ...summary,
    chatSummary: {
      totalMessages: messagesCount,
      unreadCount,
      lastMessage: lastMessage
        ? {
            id: lastMessage._id,
            senderId: lastMessage.sender,
            senderRole: lastMessage.senderRole,
            content: lastMessage.content,
            createdAt: lastMessage.createdAt,
          }
        : null,
    },
  });
});

const getOrderTimeline = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  assertOrderAccess(order, req.user);

  return sendSuccess(res, 200, 'تم جلب مراحل الطلب بنجاح / Order timeline retrieved', {
    orderId: order._id,
    orderNumber: order.orderNumber,
    status: order.status,
    activeStepIndex: STAGE_METADATA[order.status]?.stepIndex ?? -1,
    steps: buildOrderSteps(order),
    timeline: order.timeline,
  });
});

const updateOrderStatus = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  const participantRole = assertOrderAccess(order, req.user, {
    allowedRoles: [ROLES.TECHNICIAN, ROLES.ADMIN],
  });

  const {
    status: nextStatus,
    note = '',
    badgeText = null,
    estimatedRepairCostEgp,
    partsCostEgp,
    laborCostEgp,
    discountEgp,
    selectedPaymentMethod,
    invoiceItems,
  } = req.body;

  if (order.status === nextStatus) {
    return sendSuccess(res, 200, 'الطلب بالفعل في هذه المرحلة / Order is already in this status', {
      orderId: order._id,
      orderNumber: order.orderNumber,
      status: order.status,
      activeStepIndex: STAGE_METADATA[order.status]?.stepIndex ?? -1,
      steps: buildOrderSteps(order),
      timeline: order.timeline,
    });
  }

  const allowed = ALLOWED_STATUS_TRANSITIONS[order.status] || [];
  if (!allowed.includes(nextStatus)) {
    throw new ApiError(
      409,
      `لا يمكن الانتقال من حالة "${order.status}" إلى "${nextStatus}" / Invalid status transition`,
      { code: 'INVALID_STATUS_TRANSITION', details: { currentStatus: order.status, allowed } }
    );
  }

  const now = new Date();
  order.status = nextStatus;

  if (estimatedRepairCostEgp !== undefined) {
    order.pricing.estimatedRepairCostEgp = Number(estimatedRepairCostEgp);
  }
  if (partsCostEgp !== undefined) {
    order.pricing.partsCostEgp = Number(partsCostEgp);
  }
  if (laborCostEgp !== undefined) {
    order.pricing.laborCostEgp = Number(laborCostEgp);
  }
  if (selectedPaymentMethod !== undefined) {
    order.pricing.selectedPaymentMethod = selectedPaymentMethod;
    order.pricing.paymentStatus =
      selectedPaymentMethod === 'cash' ? 'pending' : 'awaiting_transfer';
  }

  let computedBadge = badgeText;
  if (!computedBadge) {
    if (nextStatus === ORDER_STATUSES.ON_THE_WAY && order.estimatedArrivalAt) {
      computedBadge = `وصول متوقع ${formatArabicTime(order.estimatedArrivalAt)}`;
    } else if (nextStatus === ORDER_STATUSES.COMPLETED) {
      computedBadge = order.warranty?.labelAr || `ضمان ${env.defaultWarrantyDays} يوم`;
    } else {
      computedBadge = formatArabicTime(now);
    }
  }

  if (nextStatus === ORDER_STATUSES.INSPECTION) {
    recalculateInvoice(order, { items: invoiceItems, discountEgp });
  }

  if (nextStatus === ORDER_STATUSES.COMPLETED) {
    recalculateInvoice(order, { items: invoiceItems, discountEgp });
    order.warranty.startsAt = now;
    const expiry = new Date(now.getTime() + (order.warranty.durationDays || env.defaultWarrantyDays) * 86400000);
    order.warranty.expiresAt = expiry;
    order.warranty.labelAr = `ضمان ${order.warranty.durationDays || env.defaultWarrantyDays} يوم`;
    await Technician.findByIdAndUpdate(order.technician._id || order.technician, {
      $inc: { completedJobsCount: 1 },
    });
  }

  order.appendTimelineEvent(nextStatus, {
    badgeText: computedBadge,
    note,
    updatedBy: req.user._id,
    timestamp: now,
  });

  await order.save();

  const payload = {
    orderId: order._id,
    orderNumber: order.orderNumber,
    status: order.status,
    activeStepIndex: STAGE_METADATA[order.status]?.stepIndex ?? -1,
    steps: buildOrderSteps(order),
    timeline: order.timeline,
    pricing: order.pricing,
    invoice: order.invoice,
    warranty: order.warranty,
    updatedByRole: participantRole,
    updatedAt: now.toISOString(),
  };

  notifyOrderParticipants(order, {
    event: 'order:statusUpdated',
    type: 'ORDER_STATUS_UPDATED',
    titleAr: STAGE_METADATA[nextStatus]?.title || 'تم تحديث حالة الطلب',
    bodyAr: note || STAGE_METADATA[nextStatus]?.subtitle || '',
    extra: payload,
  });

  return sendSuccess(res, 200, 'تم تحديث حالة الطلب بنجاح / Order status updated', payload);
});

const cancelOrder = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  const participantRole = assertOrderAccess(order, req.user, {
    allowedRoles: [ROLES.CUSTOMER, ROLES.TECHNICIAN, ROLES.ADMIN],
  });

  if (order.status === ORDER_STATUSES.CANCELLED || order.cancellation?.isCancelled) {
    throw new ApiError(409, 'الطلب ملغى بالفعل / Order is already cancelled', {
      code: 'ALREADY_CANCELLED',
    });
  }

  if (participantRole !== ROLES.ADMIN && !CANCELLABLE_STATUSES.includes(order.status)) {
    throw new ApiError(
      409,
      'لا يمكن إلغاء الطلب بعد بدء المعاينة أو إتمام الإصلاح. يرجى التواصل مع مشرف الدعم. / Cancellation is only allowed before inspection starts.',
      { code: 'CANCELLATION_NOT_ALLOWED', details: { currentStatus: order.status } }
    );
  }

  const now = new Date();
  const reason = (req.body.reason || 'إلغاء الطلب قبل وصول الفني').trim();

  order.status = ORDER_STATUSES.CANCELLED;
  order.cancellation = {
    isCancelled: true,
    cancelledAt: now,
    cancelledBy: req.user._id,
    cancelledByRole: participantRole,
    reason,
    feeAppliedEgp: 0,
  };

  order.appendTimelineEvent(ORDER_STATUSES.CANCELLED, {
    badgeText: formatArabicTime(now),
    note: reason,
    updatedBy: req.user._id,
    timestamp: now,
  });

  await order.save();

  const payload = {
    orderId: order._id,
    orderNumber: order.orderNumber,
    status: order.status,
    activeStepIndex: -1,
    canCancel: false,
    cancellation: order.cancellation,
    timeline: order.timeline,
  };

  notifyOrderParticipants(order, {
    event: 'order:cancelled',
    type: 'ORDER_CANCELLED',
    titleAr: 'تم إلغاء الطلب',
    bodyAr: `تم إلغاء الطلب رقم #${order.orderNumber}. السبب: ${reason}`,
    extra: payload,
  });

  return sendSuccess(
    res,
    200,
    'تم إلغاء الطلب مجاناً قبل وصول الفني / Order cancelled successfully',
    payload
  );
});

module.exports = {
  listMyOrders,
  createOrder,
  getOrderById,
  getOrderTimeline,
  updateOrderStatus,
  cancelOrder,
};
