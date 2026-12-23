const express = require('express');
const mongoose = require('mongoose');
const authRoutes = require('./auth.routes');
const technicianRoutes = require('./technician.routes');
const orderRoutes = require('./order.routes');
const { supportRouter } = require('./support.routes');

const router = express.Router();

router.get('/health', (_req, res) => {
  const dbStateMap = {
    0: 'disconnected',
    1: 'connected',
    2: 'connecting',
    3: 'disconnecting',
  };
  const dbState = dbStateMap[mongoose.connection.readyState] || 'unknown';
  const healthy = mongoose.connection.readyState === 1;

  res.status(healthy ? 200 : 503).json({
    success: healthy,
    service: 'moghtareb-tracking-backend',
    database: dbState,
    timestamp: new Date().toISOString(),
  });
});

router.use('/auth', authRoutes);
router.use('/technicians', technicianRoutes);
router.use('/orders', orderRoutes);
router.use('/support', supportRouter);

module.exports = router;
