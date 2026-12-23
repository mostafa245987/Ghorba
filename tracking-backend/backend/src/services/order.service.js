const mongoose = require('mongoose');
const Order = require('../models/Order');
const ApiError = require('../utils/ApiError');
const {
  ROLES,
  ORDER_STATUSES,
  ORDER_STAGE_INDEX,
  ACTIVE_STAGE_LIST,
  STAGE_METADATA,
  CANCELLABLE_STATUSES,
} = require('../utils/constants');

/**
 * Resolves an order by MongoDB ObjectId or numeric orderNumber (e.g., "9284").
 */
const findOrderByIdentifier = async (identifier, { includeSecurityCode = false, populate = true } = {}) => {
  const queryFilter = mongoose.Types.ObjectId.isValid(identifier)
    ? { _id: identifier }
    : { orderNumber: String(identifier).trim() };

  let query = Order.findOne(queryFilter);

  if (includeSecurityCode) {
    query = query.select('+securityCode');
  }

  if (populate) {
    query = query
      .populate('customer', 'fullName email phone avatarUrl')
      .populate({
        path: 'technician',
        populate: {
          path: 'user',
          select: 'fullName email phone avatarUrl',
        },
      });
  }

  const order = await query;
  if (!order) {
    throw new ApiError(404, 'الطلب غير موجود / Order not found', { code: 'ORDER_NOT_FOUND' });
  }
  return order;
};

const getParticipantRole = (order, user) => {
  if (!user) return null;
  if (user.role === ROLES.ADMIN) return ROLES.ADMIN;
  if (user.role === ROLES.SUPPORT) return ROLES.SUPPORT;

  const customerId = order.customer?._id?.toString() || order.customer?.toString();
  if (customerId && customerId === user._id.toString()) {
    return ROLES.CUSTOMER;
  }

  const techUserId =
    order.technician?.user?._id?.toString() || order.technician?.user?.toString();
  if (techUserId && techUserId === user._id.toString()) {
    return ROLES.TECHNICIAN;
  }

  return null;
};

const assertOrderAccess = (order, user, { allowedRoles = null } = {}) => {
  const participantRole = getParticipantRole(order, user);
  if (!participantRole) {
    throw new ApiError(403, 'غير مصرح لك بالوصول إلى هذا الطلب / Access denied for this order', {
      code: 'ORDER_ACCESS_DENIED',
    });
  }
  if (allowedRoles && !allowedRoles.includes(participantRole)) {
    throw new ApiError(403, 'لا تملك صلاحية تنفيذ هذا الإجراء / Insufficient permissions for this action', {
      code: 'INSUFFICIENT_ROLE',
    });
  }
  return participantRole;
};

const formatArabicTime = (date) => {
  if (!date) return null;
  const d = new Date(date);
  let hours = d.getHours();
  const minutes = String(d.getMinutes()).padStart(2, '0');
  const period = hours >= 12 ? 'م' : 'ص';
  hours = hours % 12 || 12;
  return `${String(hours).padStart(2, '0')}:${minutes} ${period}`;
};

/**
 * Builds the 4-step UI-friendly timeline matching OrderStepper in tracking_screen.dart.
 */
const buildOrderSteps = (order) => {
  const timelineByStatus = new Map();
  for (const event of order.timeline || []) {
    timelineByStatus.set(event.status, event);
  }

  return ACTIVE_STAGE_LIST.map((statusKey) => {
    const meta = STAGE_METADATA[statusKey];
    const event = timelineByStatus.get(statusKey);

    let badgeText = event?.badgeText || null;
    if (!badgeText) {
      if (statusKey === ORDER_STATUSES.CONFIRMED && event?.timestamp) {
        badgeText = formatArabicTime(event.timestamp);
      } else if (statusKey === ORDER_STATUSES.ON_THE_WAY && order.estimatedArrivalAt) {
        badgeText = `وصول متوقع ${formatArabicTime(order.estimatedArrivalAt)}`;
      } else if (statusKey === ORDER_STATUSES.COMPLETED) {
        badgeText = order.warranty?.labelAr || `ضمان ${order.warranty?.durationDays ?? 14} يوم`;
      }
    }

    const currentIdx = ORDER_STAGE_INDEX[order.status] ?? -1;
    let state = 'upcoming';
    if (order.status === ORDER_STATUSES.CANCELLED) {
      state = event ? 'completed' : 'cancelled';
    } else if (meta.stepIndex < currentIdx) {
      state = 'completed';
    } else if (meta.stepIndex === currentIdx) {
      state = 'active';
    }

    return {
      key: statusKey,
      stepIndex: meta.stepIndex,
      title: meta.title,
      subtitle: meta.subtitle,
      englishTitle: meta.englishTitle,
      badgeText,
      state,
      timestamp: event?.timestamp || null,
      note: event?.note || '',
    };
  });
};

const formatOrderSummary = (order, { participantRole = null, includeSecurityCode = false } = {}) => {
  const tech = order.technician;
  const cust = order.customer;

  const techCoords = order.technicianLocation?.coordinates || tech?.currentLocation?.coordinates;
  const custCoords = order.customerLocation?.coordinates;

  const technicianPayload = tech
    ? {
        id: tech._id,
        userId: tech.user?._id || tech.user,
        name: tech.displayName,
        phone: tech.phone,
        title: tech.title,
        skills: tech.skills,
        bio: tech.bio,
        neighborhood: tech.neighborhood,
        rating: tech.rating,
        reviewsCount: tech.reviewsCount,
        completedJobsCount: tech.completedJobsCount,
        vehicleType: tech.vehicleType,
        nationalIdVerified: tech.nationalIdVerified,
        isAvailable: tech.isAvailable,
        profileImageUrl: tech.profileImageUrl,
        ...(includeSecurityCode && order.securityCode ? { securityCode: order.securityCode } : {}),
      }
    : null;

  return {
    id: order._id,
    orderNumber: order.orderNumber,
    status: order.status,
    activeStepIndex: ORDER_STAGE_INDEX[order.status] ?? -1,
    canCancel: CANCELLABLE_STATUSES.includes(order.status) && !order.cancellation?.isCancelled,
    serviceCategory: order.serviceCategory,
    orderType: order.orderType,
    orderTypeLabel: order.orderTypeLabel,
    issueDescription: order.issueDescription,
    customer: cust
      ? {
          id: cust._id,
          fullName: cust.fullName,
          phone: cust.phone,
          avatarUrl: cust.avatarUrl || null,
        }
      : null,
    technician: technicianPayload,
    customerAddress: order.customerAddress,
    customerLocation: custCoords ? { lat: custCoords[1], lng: custCoords[0] } : null,
    technicianLocation: techCoords ? { lat: techCoords[1], lng: techCoords[0] } : null,
    tracking: {
      distanceMeters: order.distanceMeters,
      etaMinutes: order.etaMinutes,
      estimatedArrivalAt: order.estimatedArrivalAt,
      technicianLocationUpdatedAt: order.technicianLocationUpdatedAt,
    },
    steps: buildOrderSteps(order),
    timeline: order.timeline,
    pricing: order.pricing,
    invoice: order.invoice,
    warranty: order.warranty,
    cancellation: order.cancellation,
    supportSupervisor: order.supportSupervisor,
    securityCodeVerifiedAt: order.securityCodeVerifiedAt,
    viewerRole: participantRole,
    createdAt: order.createdAt,
    updatedAt: order.updatedAt,
  };
};

/**
 * Computes invoice totals cleanly with inspection fee deduction rule.
 */
const recalculateInvoice = (order, { items = null, discountEgp = null, notes = null } = {}) => {
  if (Array.isArray(items)) {
    order.invoice.items = items.map((item) => {
      const qty = Number(item.quantity) || 1;
      const unit = Number(item.unitPriceEgp) || 0;
      return {
        description: String(item.description).trim(),
        quantity: qty,
        unitPriceEgp: unit,
        totalEgp: Number((qty * unit).toFixed(2)),
      };
    });
  }

  let subtotal = 0;
  if (order.invoice.items.length > 0) {
    subtotal = order.invoice.items.reduce((sum, item) => sum + Number(item.totalEgp || 0), 0);
  } else {
    subtotal = Number(order.pricing.partsCostEgp || 0) + Number(order.pricing.laborCostEgp || 0);
    if (subtotal === 0 && order.pricing.estimatedRepairCostEgp) {
      subtotal = Number(order.pricing.estimatedRepairCostEgp);
    }
  }

  const inspectionDeduction =
    order.pricing.inspectionFeeDeductedOnRepair && subtotal > 0
      ? Math.min(Number(order.pricing.inspectionFeeEgp || 0), subtotal)
      : 0;

  const effectiveDiscount =
    discountEgp !== null && discountEgp !== undefined
      ? Number(discountEgp)
      : Number(order.pricing.discountEgp || 0);

  const totalPayable = Math.max(0, Number((subtotal - inspectionDeduction - effectiveDiscount).toFixed(2)));

  order.pricing.discountEgp = effectiveDiscount;
  order.pricing.finalRepairCostEgp = subtotal;
  order.invoice.subtotalEgp = Number(subtotal.toFixed(2));
  order.invoice.inspectionFeeDeductionEgp = Number(inspectionDeduction.toFixed(2));
  order.invoice.discountEgp = Number(effectiveDiscount.toFixed(2));
  order.invoice.totalPayableEgp = totalPayable;
  if (notes !== null && notes !== undefined) {
    order.invoice.notes = String(notes).trim();
  }
  if (!order.invoice.invoiceNumber) {
    order.invoice.invoiceNumber = `INV-${order.orderNumber}-${Date.now().toString().slice(-4)}`;
  }
  order.invoice.issuedAt = order.invoice.issuedAt || new Date();
};

module.exports = {
  findOrderByIdentifier,
  getParticipantRole,
  assertOrderAccess,
  buildOrderSteps,
  formatOrderSummary,
  formatArabicTime,
  recalculateInvoice,
};
