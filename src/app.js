const path = require('path');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const routes = require('./routes');
const { notFoundHandler, errorHandler } = require('./middleware/errorHandler');

function createApp() {
  const app = express();

  app.use(
    helmet({
      contentSecurityPolicy: {
        directives: {
          ...helmet.contentSecurityPolicy.getDefaultDirectives(),
          'img-src': ["'self'", 'data:', 'https:'],
        },
      },
    })
  );
  app.use(
    cors({
      origin: process.env.CORS_ORIGIN || '*',
    })
  );
  app.use(express.json({ limit: '1mb' }));

  if (process.env.NODE_ENV !== 'production') {
    app.set('json spaces', 2);
  }

  if (process.env.NODE_ENV !== 'test') {
    app.use(morgan('dev'));
  }

  const publicDir = path.join(__dirname, '..', 'public');
  app.use(express.static(publicDir));

  app.get('/api', (_req, res) => {
    res.json({
      success: true,
      name: 'Moghtareb Backend API (دليل المغترب)',
      endpoints: {
        health: 'GET /api/health',
        homeScreen: 'GET /api/home',
        governorateGuide: 'GET /api/governorates/:id/guide',
        listGovernorates: 'GET /api/governorates',
        updateLocation: 'PUT /api/users/location',
        toggleChecklistTask: 'PATCH /api/governorates/:id/checklist/:taskId/toggle',
        toggleSaveGuide: 'POST /api/governorates/:id/save',
        togglePlaceBookmark: 'POST /api/places/:placeId/bookmark',
        favorites: 'GET /api/users/favorites',
        register: 'POST /api/auth/register',
        login: 'POST /api/auth/login',
      },
    });
  });

  app.use('/api', routes);
  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}

module.exports = { createApp };
