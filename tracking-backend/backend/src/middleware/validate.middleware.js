const { validationResult } = require('express-validator');
const ApiError = require('../utils/ApiError');

const validateRequest = (req, _res, next) => {
  const errors = validationResult(req);
  if (errors.isEmpty()) return next();

  const details = errors.array().map((err) => ({
    field: err.path || err.param,
    message: err.msg,
  }));

  return next(
    new ApiError(400, 'بيانات الإدخال غير صالحة / Validation failed', {
      code: 'VALIDATION_ERROR',
      details,
    })
  );
};

/**
 * Strips MongoDB operator keys ($..., a.b) from request payloads to mitigate NoSQL injection.
 */
const sanitizeInput = (value) => {
  if (Array.isArray(value)) {
    return value.map(sanitizeInput);
  }
  if (value && typeof value === 'object') {
    const clean = {};
    for (const [key, val] of Object.entries(value)) {
      if (key.startsWith('$') || key.includes('.')) continue;
      clean[key] = sanitizeInput(val);
    }
    return clean;
  }
  return value;
};

const mongoSanitizeMiddleware = (req, _res, next) => {
  if (req.body) req.body = sanitizeInput(req.body);
  if (req.query) req.query = sanitizeInput(req.query);
  if (req.params) req.params = sanitizeInput(req.params);
  next();
};

module.exports = { validateRequest, mongoSanitizeMiddleware };
