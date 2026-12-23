const { Server } = require('socket.io');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { env } = require('../config/env');
const { setIO, getUserRoom } = require('../services/notification.service');
const { registerOrderSocketHandlers } = require('./order.socket');

const initSocketServer = (httpServer) => {
  const io = new Server(httpServer, {
    cors: {
      origin: env.corsOrigins.includes('*') ? true : env.corsOrigins,
      methods: ['GET', 'POST', 'PATCH'],
      credentials: true,
    },
    pingTimeout: 60000,
    pingInterval: 25000,
  });

  // Authenticate every Socket.IO connection with JWT
  io.use(async (socket, next) => {
    try {
      const authHeader = socket.handshake.headers?.authorization;
      const bearerToken =
        authHeader && authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : null;
      const token = socket.handshake.auth?.token || socket.handshake.query?.token || bearerToken;

      if (!token) {
        return next(new Error('AUTH_REQUIRED: JWT token is required for Socket.IO connection'));
      }

      const decoded = jwt.verify(token, env.jwtSecret);
      const user = await User.findById(decoded.sub);
      if (!user || !user.isActive) {
        return next(new Error('USER_NOT_FOUND: Account inactive or missing'));
      }

      socket.user = user;
      return next();
    } catch (err) {
      return next(new Error(`AUTH_FAILED: ${err.message}`));
    }
  });

  io.on('connection', (socket) => {
    const userId = socket.user._id.toString();
    socket.join(getUserRoom(userId));
    console.log(`[Socket.IO] Connected: ${userId} (${socket.user.role}) [${socket.id}]`);

    registerOrderSocketHandlers(io, socket);

    socket.on('disconnect', (reason) => {
      console.log(`[Socket.IO] Disconnected: ${userId} [${socket.id}] (${reason})`);
    });
  });

  setIO(io);
  return io;
};

module.exports = { initSocketServer };
