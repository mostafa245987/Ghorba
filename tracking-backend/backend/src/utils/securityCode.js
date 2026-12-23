const crypto = require('crypto');

/**
 * Generates a cryptographically strong, human-readable verification code
 * used to verify technician identity at the customer's doorstep (e.g. "MGT-4829").
 */
const generateSecurityCode = () => {
  const numeric = crypto.randomInt(1000, 10000);
  return `MGT-${numeric}`;
};

/**
 * Constant-time comparison for security codes.
 */
const verifySecurityCode = (expected, provided) => {
  if (!expected || !provided) return false;
  const a = Buffer.from(String(expected).trim().toUpperCase(), 'utf8');
  const b = Buffer.from(String(provided).trim().toUpperCase(), 'utf8');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
};

module.exports = { generateSecurityCode, verifySecurityCode };
