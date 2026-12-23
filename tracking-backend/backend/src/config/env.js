const dotenv = require('dotenv');

dotenv.config();

const parseOrigins = (value) => {
  if (!value || value.trim() === '') return ['*'];
  return value
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);
};

const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  isProduction: process.env.NODE_ENV === 'production',
  port: Number(process.env.PORT) || 5000,
  corsOrigins: parseOrigins(process.env.CORS_ORIGINS),
  mongoUri: process.env.MONGO_URI || '',
  jwtSecret: process.env.JWT_SECRET || '',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  bcryptSaltRounds: Number(process.env.BCRYPT_SALT_ROUNDS) || 10,
  rateLimitWindowMs: Number(process.env.RATE_LIMIT_WINDOW_MS) || 15 * 60 * 1000,
  rateLimitMax: Number(process.env.RATE_LIMIT_MAX) || 200,
  authRateLimitMax: Number(process.env.AUTH_RATE_LIMIT_MAX) || 20,
  defaultInspectionFeeEgp: Number(process.env.DEFAULT_INSPECTION_FEE_EGP) || 50,
  defaultWarrantyDays: Number(process.env.DEFAULT_WARRANTY_DAYS) || 14,
  averageScooterSpeedKmh: Number(process.env.AVERAGE_SCOOTER_SPEED_KMH) || 18,
  minEtaMinutes: Number(process.env.MIN_ETA_MINUTES) || 2,
};

const validateEnv = ({ requireMongo = true } = {}) => {
  const missing = [];
  if (requireMongo && !env.mongoUri) missing.push('MONGO_URI');
  if (!env.jwtSecret) missing.push('JWT_SECRET');

  if (missing.length > 0) {
    throw new Error(
      `Missing required environment variable(s): ${missing.join(', ')}. Copy .env.example to .env and fill them in.`
    );
  }

  if (env.jwtSecret.length < 16) {
    throw new Error('JWT_SECRET must be at least 16 characters long (32+ recommended).');
  }
};

module.exports = { env, validateEnv };
