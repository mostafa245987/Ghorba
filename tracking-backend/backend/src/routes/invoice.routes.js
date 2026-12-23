const express = require('express');
const { getOrderInvoice, updateOrderInvoice } = require('../controllers/invoice.controller');
const { validateRequest } = require('../middleware/validate.middleware');
const { objectIdOrOrderNumber, updateInvoiceEstimateValidation } = require('../utils/validators');

const router = express.Router({ mergeParams: true });

router.get('/', objectIdOrOrderNumber, validateRequest, getOrderInvoice);
router.patch('/', updateInvoiceEstimateValidation, validateRequest, updateOrderInvoice);

module.exports = router;
