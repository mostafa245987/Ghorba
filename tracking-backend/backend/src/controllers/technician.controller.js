const Technician = require('../models/Technician');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { sendSuccess } = require('../utils/response');
const { ROLES } = require('../utils/constants');
const { verifySecurityCode } = require('../utils/securityCode');
const { findOrderByIdentifier, assertOrderAccess } = require('../services/order.service');
const { notifyOrderParticipants } = require('../services/notification.service');

/**
 * Public-safe list of technicians (authenticated users). Never exposes security codes.
 */
const listTechnicians = asyncHandler(async (req, res) => {
  const filter = {};
  if (typeof req.query.skill === 'string' && req.query.skill.trim()) {
    filter.skills = req.query.skill.trim();
  }
  if (typeof req.query.neighborhood === 'string' && req.query.neighborhood.trim()) {
    filter.neighborhood = req.query.neighborhood.trim();
  }
  if (req.query.available === 'true') filter.isAvailable = true;

  const technicians = await Technician.find(filter)
    .sort({ rating: -1, reviewsCount: -1 })
    .limit(50)
    .select('-__v');

  return sendSuccess(res, 200, 'تم جلب قائمة الفنيين / Technicians retrieved', technicians);
});

const getTechnicianById = asyncHandler(async (req, res) => {
  const technician = await Technician.findById(req.params.techId).select('-__v');
  if (!technician) {
    throw new ApiError(404, 'الفني غير موجود / Technician not found', { code: 'TECHNICIAN_NOT_FOUND' });
  }
  return sendSuccess(res, 200, 'تم جلب بيانات الفني / Technician profile retrieved', technician);
});

/**
 * GET /api/orders/:id/technician
 * Returns the assigned technician info for this order.
 * Security verification code is included ONLY when the requester is the authenticated
 * customer who owns the order.
 */
const getOrderTechnician = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id, { includeSecurityCode: true });
  const participantRole = assertOrderAccess(order, req.user);

  const tech = order.technician;
  if (!tech) {
    throw new ApiError(404, 'لا يوجد فني مخصص لهذا الطلب / No technician assigned', {
      code: 'TECHNICIAN_NOT_ASSIGNED',
    });
  }

  const canViewSecurityCode = participantRole === ROLES.CUSTOMER;

  const responsePayload = {
    id: tech._id,
    userId: tech.user?._id || tech.user,
    orderId: order._id,
    orderNumber: order.orderNumber,
    name: tech.displayName,
    phone: tech.phone,
    title: tech.title,
    skills: tech.skills,
    bio: tech.bio,
    neighborhood: tech.neighborhood,
    rating: tech.rating,
    reviewsCount: tech.reviewsCount,
    ratingSummaryAr: `★ ${tech.rating.toFixed(1)} في ${tech.title} (${tech.reviewsCount} تقييم حقيقي)`,
    completedJobsCount: tech.completedJobsCount,
    vehicleType: tech.vehicleType,
    nationalIdVerified: tech.nationalIdVerified,
    isAvailable: tech.isAvailable,
    profileImageUrl: tech.profileImageUrl,
    securityCodeVerifiedAt: order.securityCodeVerifiedAt,
    ...(canViewSecurityCode
      ? {
          securityCode: order.securityCode,
          safetyNoticeAr: `أمانك أولاً: اطلب من الفني تطابق كود التحقق ${order.securityCode} وبطاقة الهوية قبل دخوله للمنزل.`,
        }
      : {}),
  };

  return sendSuccess(res, 200, 'تم جلب بيانات الفني بنجاح / Order technician retrieved', responsePayload);
});

/**
 * POST /api/orders/:id/verify-code
 * Allows the assigned technician to verify the doorstep security code given by the customer.
 */
const verifyOrderSecurityCode = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id, { includeSecurityCode: true });
  assertOrderAccess(order, req.user, { allowedRoles: [ROLES.TECHNICIAN, ROLES.ADMIN] });

  const isValid = verifySecurityCode(order.securityCode, req.body.code);
  if (!isValid) {
    throw new ApiError(400, 'كود الأمان غير مطابق / Security code does not match', {
      code: 'INVALID_SECURITY_CODE',
    });
  }

  order.securityCodeVerifiedAt = new Date();
  await order.save();

  notifyOrderParticipants(order, {
    event: 'order:securityCodeVerified',
    type: 'SECURITY_CODE_VERIFIED',
    titleAr: 'تم التحقق من هوية الفني',
    bodyAr: 'تم مطابقة كود الأمان بنجاح قبل دخول الفني للمنزل.',
    extra: { verifiedAt: order.securityCodeVerifiedAt },
  });

  return sendSuccess(res, 200, 'تم التحقق من كود الأمان بنجاح / Security code verified', {
    verified: true,
    verifiedAt: order.securityCodeVerifiedAt,
  });
});

module.exports = {
  listTechnicians,
  getTechnicianById,
  getOrderTechnician,
  verifyOrderSecurityCode,
};
