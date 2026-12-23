const express = require('express');
const {
  listMyOrders,
  createOrder,
  getOrderById,
  getOrderTimeline,
  updateOrderStatus,
  cancelOrder,
} = require('../controllers/order.controller');
const {
  getOrderTechnician,
  verifyOrderSecurityCode,
} = require('../controllers/technician.controller');
const trackingRoutes = require('./tracking.routes');
const messageRoutes = require('./message.routes');
const { orderSupportRouter } = require('./support.routes');
const invoiceRoutes = require('./invoice.routes');
const { protect, authorizeRoles } = require('../middleware/auth.middleware');
const { validateRequest } = require('../middleware/validate.middleware');
const {
  objectIdOrOrderNumber,
  createOrderValidation,
  updateStatusValidation,
  cancelOrderValidation,
  verifyCodeValidation,
  paginationValidation,
} = require('../utils/validators');
const { ROLES } = require('../utils/constants');

const router = express.Router();

router.use(protect);

// Order collection routes
router.get('/', paginationValidation, validateRequest, listMyOrders);
router.post(
  '/',
  authorizeRoles(ROLES.CUSTOMER, ROLES.ADMIN),
  createOrderValidation,
  validateRequest,
  createOrder
);

// Single order routes (accepts MongoDB _id or orderNumber like "9284")
router.get('/:id', objectIdOrOrderNumber, validateRequest, getOrderById);
router.get('/:id/timeline', objectIdOrOrderNumber, validateRequest, getOrderTimeline);
router.get('/:id/technician', objectIdOrOrderNumber, validateRequest, getOrderTechnician);
router.post('/:id/verify-code', verifyCodeValidation, validateRequest, verifyOrderSecurityCode);
router.patch('/:id/status', updateStatusValidation, validateRequest, updateOrderStatus);
router.patch('/:id/cancel', cancelOrderValidation, validateRequest, cancelOrder);

// Nested resource routes
router.use('/:id/tracking', trackingRoutes);
router.use('/:id/messages', messageRoutes);
router.use('/:id/support', orderSupportRouter);
router.use('/:id/invoice', invoiceRoutes);

module.exports = router;
