const rateLimit = require('express-rate-limit');
const { env } = require('../config/env');

const apiLimiter = rateLimit({
  windowMs: env.rateLimitWindowMs,
  max: env.rateLimitMax,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    message: 'تم تجاوز الحد المسموح للطلبات، يرجى المحاولة لاحقاً / Too many requests',
    code: 'RATE_LIMIT_EXCEEDED',
  },
});

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: env.authRateLimitMax,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    message: 'محاولات تسجيل دخول كثيرة، يرجى الانتظار قليلاً / Too many authentication attempts',
    code: 'AUTH_RATE_LIMIT_EXCEEDED',
  },
});

const messageLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 30,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    message: 'تم إرسال رسائل كثيرة في وقت قصير / Message rate limit exceeded',
    code: 'MESSAGE_RATE_LIMIT_EXCEEDED',
  },
});

module.exports = { apiLimiter, authLimiter, messageLimiter };
