const express = require('express');
const { getOrderTracking, updateTechnicianLocation } = require('../controllers/tracking.controller');
const { validateRequest } = require('../middleware/validate.middleware');
const { objectIdOrOrderNumber, updateLocationValidation } = require('../utils/validators');

const router = express.Router({ mergeParams: true });

router.get('/', objectIdOrOrderNumber, validateRequest, getOrderTracking);
router.patch('/location', updateLocationValidation, validateRequest, updateTechnicianLocation);

module.exports = router;
