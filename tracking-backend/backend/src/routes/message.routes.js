const express = require('express');
const { getOrderMessages, sendOrderMessage, markMessagesRead } = require('../controllers/message.controller');
const { messageLimiter } = require('../middleware/rateLimit.middleware');
const { validateRequest } = require('../middleware/validate.middleware');
const {
  objectIdOrOrderNumber,
  sendMessageValidation,
  paginationValidation,
} = require('../utils/validators');

const router = express.Router({ mergeParams: true });

router.get('/', objectIdOrOrderNumber, paginationValidation, validateRequest, getOrderMessages);
router.post('/', messageLimiter, sendMessageValidation, validateRequest, sendOrderMessage);
router.patch('/read', objectIdOrOrderNumber, validateRequest, markMessagesRead);

module.exports = router;
