const jwt = require('jsonwebtoken');
const { getDb } = require('../config/db');
const { AppError } = require('./errorHandler');

const JWT_SECRET = process.env.JWT_SECRET || 'dev-secret-moghtareb';
const DEFAULT_DEMO_USER_ID = process.env.DEFAULT_DEMO_USER_ID || 'user-ahmed';

/**
 * Resolves the authenticated user from:
 * 1) Authorization: Bearer <token>
 * 2) x-user-id header (convenient for local/testing)
 * 3) Default demo user (so Flutter screens work out-of-the-box without requiring login first)
 */
function resolveUser(req, _res, next) {
  const db = getDb();
  const authHeader = req.headers.authorization;

  if (authHeader && authHeader.startsWith('Bearer ')) {
    const token = authHeader.slice(7).trim();
    try {
      const payload = jwt.verify(token, JWT_SECRET);
      const user = db.users.find((u) => u.id === payload.sub);
      if (!user) {
        return next(new AppError('المستخدم المرتبط بالرمز غير موجود', 401));
      }
      req.user = user;
      req.authMode = 'jwt';
      return next();
    } catch (_err) {
      return next(new AppError('رمز الدخول غير صالح أو منتهي الصلاحية', 401));
    }
  }

  const headerUserId = req.headers['x-user-id'];
  if (headerUserId) {
    const user = db.users.find((u) => u.id === headerUserId);
    if (!user) {
      return next(new AppError('المستخدم غير موجود', 404));
    }
    req.user = user;
    req.authMode = 'header';
    return next();
  }

  const demoUser = db.users.find((u) => u.id === DEFAULT_DEMO_USER_ID) || db.users[0];
  if (!demoUser) {
    return next(new AppError('لا يوجد مستخدم افتراضي في قاعدة البيانات', 500));
  }

  req.user = demoUser;
  req.authMode = 'demo';
  return next();
}

function requireJwt(req, _res, next) {
  if (req.authMode !== 'jwt') {
    return next(new AppError('هذا الإجراء يتطلب تسجيل الدخول عبر Bearer Token', 401));
  }
  return next();
}

function signToken(user) {
  return jwt.sign(
    { sub: user.id, email: user.email },
    JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRES_IN || '30d' }
  );
}

function sanitizeUser(user) {
  return {
    id: user.id,
    fullName: user.fullName,
    firstName: user.firstName,
    email: user.email,
    selectedGovernorateId: user.selectedGovernorateId,
    savedPlaceIds: user.savedPlaceIds,
    savedGuideIds: user.savedGuideIds,
    createdAt: user.createdAt,
  };
}

module.exports = {
  resolveUser,
  requireJwt,
  signToken,
  sanitizeUser,
};
