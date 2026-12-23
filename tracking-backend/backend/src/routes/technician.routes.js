const express = require('express');
const { listTechnicians, getTechnicianById } = require('../controllers/technician.controller');
const { protect } = require('../middleware/auth.middleware');
const { param } = require('express-validator');
const { validateRequest } = require('../middleware/validate.middleware');

const router = express.Router();

router.use(protect);
router.get('/', listTechnicians);
router.get('/:techId', param('techId').isMongoId().withMessage('Valid technician ID required'), validateRequest, getTechnicianById);

module.exports = router;
