const { env } = require('../config/env');
const ApiError = require('../utils/ApiError');
const { sendError } = require('../utils/response');

const notFoundHandler = (req, _res, next) => {
  next(
    new ApiError(404, `المسار غير موجود: ${req.method} ${req.originalUrl}`, {
      code: 'ROUTE_NOT_FOUND',
    })
  );
};

// eslint-disable-next-line no-unused-vars
const errorHandler = (err, _req, res, _next) => {
  let statusCode = err.statusCode || 500;
  let message = err.message || 'Internal server error';
  let code = err.code || 'INTERNAL_ERROR';
  let details = err.details || null;

  // Mongoose invalid ObjectId
  if (err.name === 'CastError') {
    statusCode = 400;
    message = `Invalid value for field: ${err.path}`;
    code = 'INVALID_ID';
  }

  // Mongoose duplicate key
  if (err.code === 11000) {
    statusCode = 409;
    const fields = Object.keys(err.keyPattern || {});
    message = `Duplicate value for field(s): ${fields.join(', ')}`;
    code = 'DUPLICATE_KEY';
  }

  // Mongoose validation error
  if (err.name === 'ValidationError') {
    statusCode = 400;
    code = 'MONGOOSE_VALIDATION_ERROR';
    details = Object.values(err.errors || {}).map((e) => ({
      field: e.path,
      message: e.message,
    }));
    message = 'بيانات غير صالحة / Validation error';
  }

  if (!env.isProduction && statusCode >= 500) {
    console.error('[Error]', err);
  }

  if (env.isProduction && statusCode >= 500) {
    message = 'حدث خطأ داخلي في الخادم / Internal server error';
    details = null;
  }

  return sendError(res, statusCode, message, code, details);
};

module.exports = { notFoundHandler, errorHandler };
