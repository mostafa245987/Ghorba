const { body, param, query } = require('express-validator');
const {
  ORDER_STATUSES,
  SUPPORT_CATEGORIES,
  SUPPORT_STATUSES,
  ROLES,
} = require('./constants');

const objectIdOrOrderNumber = param('id')
  .trim()
  .notEmpty()
  .withMessage('Order identifier is required')
  .matches(/^([0-9a-fA-F]{24}|[0-9]{3,12})$/)
  .withMessage('Order identifier must be a valid ObjectId or order number');

const registerValidation = [
  body('fullName').trim().isLength({ min: 2, max: 100 }).withMessage('Full name must be 2–100 characters'),
  body('email').trim().isEmail().withMessage('Valid email is required').normalizeEmail(),
  body('phone')
    .trim()
    .matches(/^\+?[0-9]{10,15}$/)
    .withMessage('Phone number must contain 10–15 digits'),
  body('password')
    .isString()
    .isLength({ min: 8, max: 128 })
    .withMessage('Password must be 8–128 characters'),
  body('role')
    .optional()
    .isIn([ROLES.CUSTOMER, ROLES.TECHNICIAN])
    .withMessage('Self-registration role can only be customer or technician'),
  body('technicianProfile.displayName').optional().trim().isLength({ min: 2, max: 100 }),
  body('technicianProfile.title').optional().trim().isLength({ min: 2, max: 120 }),
  body('technicianProfile.bio').optional().trim().isLength({ max: 500 }),
  body('technicianProfile.neighborhood').optional().trim().isLength({ min: 2, max: 100 }),
  body('technicianProfile.skills').optional().isArray({ min: 1 }),
  body('technicianProfile.skills.*').optional().isString().trim().isLength({ min: 2, max: 60 }),
  body('technicianProfile.vehicleType')
    .optional()
    .isIn(['scooter', 'motorcycle', 'car', 'van', 'on_foot']),
];

const loginValidation = [
  body('identifier')
    .optional()
    .trim()
    .notEmpty()
    .withMessage('Email or phone is required'),
  body('email').optional().trim().isEmail().withMessage('Valid email is required').normalizeEmail(),
  body('phone')
    .optional()
    .trim()
    .matches(/^\+?[0-9]{10,15}$/)
    .withMessage('Valid phone number is required'),
  body('password').isString().notEmpty().withMessage('Password is required'),
  body().custom((value) => {
    if (!value.identifier && !value.email && !value.phone) {
      throw new Error('Provide identifier, email, or phone to login');
    }
    return true;
  }),
];

const createOrderValidation = [
  body('technicianId').isMongoId().withMessage('Valid technicianId is required'),
  body('serviceCategory').optional().trim().isLength({ min: 2, max: 100 }),
  body('orderType').optional().isIn(['emergency', 'scheduled']),
  body('issueDescription').optional().trim().isLength({ max: 1000 }),
  body('customerAddress.label').optional().trim().isLength({ min: 1, max: 100 }),
  body('customerAddress.street').optional().trim().isLength({ max: 200 }),
  body('customerAddress.neighborhood').optional().trim().isLength({ min: 2, max: 100 }),
  body('customerAddress.city').optional().trim().isLength({ max: 100 }),
  body('customerAddress.building').optional().trim().isLength({ max: 50 }),
  body('customerAddress.apartment').optional().trim().isLength({ max: 50 }),
  body('customerLocation.lat').isFloat({ min: -90, max: 90 }).withMessage('Valid customer latitude is required'),
  body('customerLocation.lng').isFloat({ min: -180, max: 180 }).withMessage('Valid customer longitude is required'),
];

const updateStatusValidation = [
  objectIdOrOrderNumber,
  body('status')
    .isIn([
      ORDER_STATUSES.CONFIRMED,
      ORDER_STATUSES.ON_THE_WAY,
      ORDER_STATUSES.INSPECTION,
      ORDER_STATUSES.COMPLETED,
    ])
    .withMessage('Invalid target order status'),
  body('note').optional().trim().isLength({ max: 500 }),
  body('badgeText').optional().trim().isLength({ max: 60 }),
  body('estimatedRepairCostEgp').optional().isFloat({ min: 0 }),
  body('partsCostEgp').optional().isFloat({ min: 0 }),
  body('laborCostEgp').optional().isFloat({ min: 0 }),
  body('discountEgp').optional().isFloat({ min: 0 }),
  body('selectedPaymentMethod').optional().isIn(['cash', 'instapay_wallet']),
  body('invoiceItems').optional().isArray(),
  body('invoiceItems.*.description').optional().trim().isLength({ min: 1, max: 200 }),
  body('invoiceItems.*.quantity').optional().isInt({ min: 1, max: 100 }),
  body('invoiceItems.*.unitPriceEgp').optional().isFloat({ min: 0 }),
];

const updateLocationValidation = [
  objectIdOrOrderNumber,
  body('lat').isFloat({ min: -90, max: 90 }).withMessage('Latitude must be between -90 and 90'),
  body('lng').isFloat({ min: -180, max: 180 }).withMessage('Longitude must be between -180 and 180'),
];

const sendMessageValidation = [
  objectIdOrOrderNumber,
  body('content')
    .trim()
    .isLength({ min: 1, max: 2000 })
    .withMessage('Message content must be 1–2000 characters'),
];

const cancelOrderValidation = [
  objectIdOrOrderNumber,
  body('reason')
    .optional()
    .trim()
    .isLength({ max: 500 })
    .withMessage('Cancellation reason must not exceed 500 characters'),
];

const createSupportValidation = [
  objectIdOrOrderNumber,
  body('category')
    .optional()
    .isIn(SUPPORT_CATEGORIES)
    .withMessage('Invalid support category'),
  body('subject')
    .trim()
    .isLength({ min: 3, max: 160 })
    .withMessage('Subject must be 3–160 characters'),
  body('description')
    .trim()
    .isLength({ min: 5, max: 2000 })
    .withMessage('Description must be 5–2000 characters'),
  body('priority')
    .optional()
    .isIn(['low', 'medium', 'high', 'urgent'])
    .withMessage('Invalid priority level'),
];

const updateSupportStatusValidation = [
  param('requestId').isMongoId().withMessage('Valid support request ID is required'),
  body('status')
    .isIn(Object.values(SUPPORT_STATUSES))
    .withMessage('Invalid support status'),
  body('resolutionNote').optional().trim().isLength({ max: 1000 }),
];

const updateInvoiceEstimateValidation = [
  objectIdOrOrderNumber,
  body('estimatedRepairCostEgp').optional().isFloat({ min: 0 }),
  body('partsCostEgp').optional().isFloat({ min: 0 }),
  body('laborCostEgp').optional().isFloat({ min: 0 }),
  body('discountEgp').optional().isFloat({ min: 0 }),
  body('selectedPaymentMethod').optional().isIn(['cash', 'instapay_wallet']),
  body('approveEstimate').optional().isBoolean(),
  body('items').optional().isArray(),
  body('items.*.description').optional().trim().isLength({ min: 1, max: 200 }),
  body('items.*.quantity').optional().isInt({ min: 1, max: 100 }),
  body('items.*.unitPriceEgp').optional().isFloat({ min: 0 }),
  body('notes').optional().trim().isLength({ max: 500 }),
];

const verifyCodeValidation = [
  objectIdOrOrderNumber,
  body('code')
    .trim()
    .isLength({ min: 4, max: 16 })
    .withMessage('Verification code is required'),
];

const paginationValidation = [
  query('page').optional().isInt({ min: 1 }).toInt(),
  query('limit').optional().isInt({ min: 1, max: 100 }).toInt(),
];

module.exports = {
  objectIdOrOrderNumber,
  registerValidation,
  loginValidation,
  createOrderValidation,
  updateStatusValidation,
  updateLocationValidation,
  sendMessageValidation,
  cancelOrderValidation,
  createSupportValidation,
  updateSupportStatusValidation,
  updateInvoiceEstimateValidation,
  verifyCodeValidation,
  paginationValidation,
};
