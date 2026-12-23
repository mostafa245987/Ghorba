const express = require('express');
const {
  getTechnicianDetails,
  toggleTechnicianFavorite,
} = require('../controllers/technicianController');

const router = express.Router();

// API 1: جلب كل بيانات شاشة تفاصيل الفني
router.get('/:id', getTechnicianDetails);

// API 2: إضافة أو إزالة الفني من المفضلة
router.patch('/:id/favorite', toggleTechnicianFavorite);

module.exports = router;
