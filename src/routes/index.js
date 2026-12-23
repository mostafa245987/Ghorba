const express = require('express');
const { resolveUser } = require('../middleware/auth');
const { createRateLimiter } = require('../middleware/rateLimit');
const authController = require('../controllers/authController');
const homeController = require('../controllers/homeController');
const governorateController = require('../controllers/governorateController');
const userController = require('../controllers/userController');
const adminController = require('../controllers/adminController');

const router = express.Router();

const windowMs = Number(process.env.RATE_LIMIT_WINDOW_MS) || 60 * 1000;
const apiLimiter = createRateLimiter({
  windowMs,
  maxRequests: Number(process.env.RATE_LIMIT_API_MAX) || 120,
});
const externalLimiter = createRateLimiter({
  windowMs,
  maxRequests: Number(process.env.RATE_LIMIT_EXTERNAL_MAX) || 35,
  message: 'تم تجاوز الحد المسموح لطلبات البحث عن الأماكن الحقيقية، يرجى الانتظار دقيقة',
});

// General API rate limit
router.use(apiLimiter);

// Health check
router.get('/health', (_req, res) => {
  res.json({
    success: true,
    status: 'ok',
    service: 'moghtareb-backend',
    timestamp: new Date().toISOString(),
  });
});

// Google Places photo proxy (keeps API key strictly on server)
router.get('/places/photo', homeController.proxyPlacePhoto);

// Auth routes
router.post('/auth/register', authController.register);
router.post('/auth/login', authController.login);
router.get('/auth/me', resolveUser, authController.getMe);

// All app routes resolve the current user (JWT, x-user-id header, or seeded demo user)
router.use(resolveUser);

// Screen 4: Home Dashboard
router.get('/home', externalLimiter, homeController.getHomeDashboard);
router.get('/categories', homeController.getCategories);
router.get('/places/status', homeController.getPlacesStatus);
router.get('/places/live', externalLimiter, homeController.getPlaces);
router.get('/places', externalLimiter, homeController.getPlaces);
router.get('/places/:placeId', homeController.getPlaceById);
router.post('/places/:placeId/bookmark', homeController.togglePlaceBookmark);
router.get('/notifications', homeController.getNotifications);
router.patch('/notifications/:id/read', homeController.markNotificationRead);

// Automatic GPS reverse geocoding & user location/favorites
router.get('/location/reverse', externalLimiter, governorateController.reverseGeocodeLocation);
router.put('/users/location', externalLimiter, userController.updateLocation);
router.get('/users/favorites', userController.getFavorites);

// Screens 5 & 6: Governorate Detail / Newcomer Guide
router.get('/governorates/search', externalLimiter, governorateController.searchLocations);
router.get('/governorates', governorateController.listGovernorates);
router.get('/governorates/:id/guide', governorateController.getGovernorateGuide);
router.get('/governorates/:id/emergency', governorateController.getEmergencyContacts);
router.get('/governorates/:id/checklist', governorateController.getChecklist);
router.patch(
  '/governorates/:id/checklist/:taskId/toggle',
  governorateController.toggleChecklistTask
);
router.put(
  '/governorates/:id/checklist/:taskId',
  governorateController.setChecklistTaskState
);
router.get('/governorates/:id/tips', governorateController.getTips);
router.post('/governorates/:id/save', governorateController.toggleSaveGuide);

// Admin Places Enrichment Agent & Compliance Report APIs
router.get('/admin/enrichment/report', adminController.getReport);
router.get('/admin/enrichment/job', adminController.getJob);
router.post('/admin/enrichment/run', externalLimiter, adminController.runAgent);
router.post('/admin/enrichment/stop', adminController.stopAgent);
router.post('/admin/enrichment/places/:placeId/process', externalLimiter, adminController.processOne);
router.post('/admin/enrichment/places/:placeId/verify', adminController.verifyMatch);
router.get('/admin/enrichment/places/:placeId/live', externalLimiter, adminController.getLivePlace);

module.exports = router;
