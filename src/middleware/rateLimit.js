/**
 * Zero-dependency in-memory rate limiter for protecting local & upstream APIs.
 */
function createRateLimiter({
  windowMs = 60 * 1000,
  maxRequests = 120,
  message = 'تم تجاوز الحد المسموح للطلبات، يرجى المحاولة بعد قليل',
} = {}) {
  const buckets = new Map();

  // Periodic cleanup of expired buckets
  const interval = setInterval(() => {
    const now = Date.now();
    for (const [key, entry] of buckets.entries()) {
      if (now > entry.resetAt) {
        buckets.delete(key);
      }
    }
  }, Math.max(windowMs, 30 * 1000));
  if (typeof interval.unref === 'function') interval.unref();

  return (req, res, next) => {
    const ip = req.ip || req.socket?.remoteAddress || 'unknown';
    const key = `${ip}`;
    const now = Date.now();

    let entry = buckets.get(key);
    if (!entry || now > entry.resetAt) {
      entry = { count: 0, resetAt: now + windowMs };
      buckets.set(key, entry);
    }

    entry.count += 1;
    const remaining = Math.max(0, maxRequests - entry.count);
    res.setHeader('X-RateLimit-Limit', String(maxRequests));
    res.setHeader('X-RateLimit-Remaining', String(remaining));
    res.setHeader('X-RateLimit-Reset', String(Math.ceil(entry.resetAt / 1000)));

    if (entry.count > maxRequests) {
      const retryAfterSec = Math.max(1, Math.ceil((entry.resetAt - now) / 1000));
      res.setHeader('Retry-After', String(retryAfterSec));
      return res.status(429).json({
        success: false,
        message,
        retryAfterSeconds: retryAfterSec,
      });
    }

    return next();
  };
}

module.exports = { createRateLimiter };
