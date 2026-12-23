const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { env } = require('../config/env');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');

const extractBearerToken = (authHeader) => {
  if (!authHeader || typeof authHeader !== 'string') return null;
  if (!authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.slice(7).trim();
  return token || null;
};

const protect = asyncHandler(async (req, _res, next) => {
  const token = extractBearerToken(req.headers.authorization);
  if (!token) {
    throw new ApiError(401, 'يجب تسجيل الدخول أولاً / Authentication token is required', {
      code: 'AUTH_REQUIRED',
    });
  }

  let decoded;
  try {
    decoded = jwt.verify(token, env.jwtSecret);
  } catch (err) {
    if (err.name === 'TokenExpiredError') {
      throw new ApiError(401, 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مجدداً / Token expired', {
        code: 'TOKEN_EXPIRED',
      });
    }
    throw new ApiError(401, 'رمز الدخول غير صالح / Invalid authentication token', {
      code: 'TOKEN_INVALID',
    });
  }

  const user = await User.findById(decoded.sub);
  if (!user || !user.isActive) {
    throw new ApiError(401, 'الحساب غير موجود أو معطل / User account not found or inactive', {
      code: 'USER_NOT_FOUND',
    });
  }

  req.user = user;
  next();
});

const authorizeRoles = (...roles) => (req, _res, next) => {
  if (!req.user || !roles.includes(req.user.role)) {
    return next(
      new ApiError(403, 'غير مصرح لك بتنفيذ هذا الإجراء / Forbidden for your role', {
        code: 'ROLE_FORBIDDEN',
      })
    );
  }
  return next();
};

module.exports = { protect, authorizeRoles, extractBearerToken };
