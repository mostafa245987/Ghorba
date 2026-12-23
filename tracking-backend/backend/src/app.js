const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const { env } = require('./config/env');
const routes = require('./routes');
const { apiLimiter } = require('./middleware/rateLimit.middleware');
const { mongoSanitizeMiddleware } = require('./middleware/validate.middleware');
const { notFoundHandler, errorHandler } = require('./middleware/error.middleware');

const app = express();

// Trust first proxy when deployed behind Nginx / Render / Railway / Heroku
app.set('trust proxy', 1);

// Security headers
app.use(helmet());

// CORS
app.use(
  cors({
    origin: env.corsOrigins.includes('*') ? true : env.corsOrigins,
    credentials: true,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization'],
  })
);

// Request logging
if (!env.isProduction) {
  app.use(morgan('dev'));
}

// Body parsers with strict size limit
app.use(express.json({ limit: '100kb' }));
app.use(express.urlencoded({ extended: true, limit: '100kb' }));

// Strip MongoDB operator keys to prevent NoSQL injection
app.use(mongoSanitizeMiddleware);

// Global API rate limiter
app.use('/api', apiLimiter);

// Root welcome endpoint
app.get('/', (_req, res) => {
  res.json({
    success: true,
    name: 'Moghtareb Tracking Backend API',
    version: '1.0.0',
    health: '/api/health',
  });
});

// Mount API routes
app.use('/api', routes);

// 404 & centralized error handler
app.use(notFoundHandler);
app.use(errorHandler);

module.exports = app;
