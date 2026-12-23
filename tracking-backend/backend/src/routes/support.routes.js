const express = require('express');
const {
  createSupportRequest,
  getOrderSupportRequests,
  getSupportRequestById,
  updateSupportRequestStatus,
} = require('../controllers/support.controller');
const { protect, authorizeRoles } = require('../middleware/auth.middleware');
const { validateRequest } = require('../middleware/validate.middleware');
const { param } = require('express-validator');
const {
  objectIdOrOrderNumber,
  createSupportValidation,
  updateSupportStatusValidation,
} = require('../utils/validators');
const { ROLES } = require('../utils/constants');

const orderSupportRouter = express.Router({ mergeParams: true });
orderSupportRouter.get('/', objectIdOrOrderNumber, validateRequest, getOrderSupportRequests);
orderSupportRouter.post('/', createSupportValidation, validateRequest, createSupportRequest);

const supportRouter = express.Router();
supportRouter.use(protect);
supportRouter.get(
  '/:requestId',
  param('requestId').isMongoId().withMessage('Valid support request ID required'),
  validateRequest,
  getSupportRequestById
);
supportRouter.patch(
  '/:requestId',
  authorizeRoles(ROLES.SUPPORT, ROLES.ADMIN),
  updateSupportStatusValidation,
  validateRequest,
  updateSupportRequestStatus
);

module.exports = { orderSupportRouter, supportRouter };
