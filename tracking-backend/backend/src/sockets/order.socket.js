const Message = require('../models/Message');
const { ROLES } = require('../utils/constants');
const { findOrderByIdentifier, assertOrderAccess } = require('../services/order.service');
const { updateOrderTechnicianLocation } = require('../services/tracking.service');
const { getOrderRoom, notifyOrderParticipants } = require('../services/notification.service');
const { formatMessage } = require('../controllers/message.controller');

const registerOrderSocketHandlers = (io, socket) => {
  const ackError = (ack, err) => {
    const payload = {
      success: false,
      code: err.code || 'SOCKET_ERROR',
      message: err.message || 'Socket operation failed',
    };
    if (typeof ack === 'function') ack(payload);
    socket.emit('error', payload);
  };

  socket.on('order:join', async (data = {}, ack) => {
    try {
      const orderId = data.orderId || data.id;
      if (!orderId) {
        throw Object.assign(new Error('orderId is required'), { code: 'ORDER_ID_REQUIRED' });
      }
      const order = await findOrderByIdentifier(orderId);
      const participantRole = assertOrderAccess(order, socket.user);

      const room = getOrderRoom(order._id);
      await socket.join(room);

      const response = {
        success: true,
        orderId: order._id.toString(),
        orderNumber: order.orderNumber,
        room,
        role: participantRole,
      };
      if (typeof ack === 'function') ack(response);
    } catch (err) {
      ackError(ack, err);
    }
  });

  socket.on('order:leave', async (data = {}, ack) => {
    try {
      const orderId = data.orderId || data.id;
      if (orderId) {
        const order = await findOrderByIdentifier(orderId);
        await socket.leave(getOrderRoom(order._id));
      }
      if (typeof ack === 'function') ack({ success: true });
    } catch (err) {
      ackError(ack, err);
    }
  });

  socket.on('tracking:update', async (data = {}, ack) => {
    try {
      const { orderId, lat, lng } = data;
      const hasValidLat = lat !== null && lat !== undefined && lat !== '' && typeof lat !== 'boolean';
      const hasValidLng = lng !== null && lng !== undefined && lng !== '' && typeof lng !== 'boolean';
      const latNum = Number(lat);
      const lngNum = Number(lng);
      if (
        !orderId ||
        !hasValidLat ||
        !hasValidLng ||
        !Number.isFinite(latNum) ||
        !Number.isFinite(lngNum) ||
        latNum < -90 ||
        latNum > 90 ||
        lngNum < -180 ||
        lngNum > 180
      ) {
        throw Object.assign(new Error('Valid orderId, lat, and lng are required'), { code: 'INVALID_COORDINATES' });
      }

      const order = await findOrderByIdentifier(orderId);
      assertOrderAccess(order, socket.user, { allowedRoles: [ROLES.TECHNICIAN, ROLES.ADMIN] });

      if (order.status === 'cancelled' || order.status === 'completed') {
        throw Object.assign(
          new Error('Cannot update technician location for a completed or cancelled order'),
          { code: 'TRACKING_INACTIVE' }
        );
      }

      const payload = await updateOrderTechnicianLocation(order, latNum, lngNum);
      io.to(getOrderRoom(order._id)).emit('tracking:updated', payload);

      if (typeof ack === 'function') ack({ success: true, data: payload });
    } catch (err) {
      ackError(ack, err);
    }
  });

  socket.on('chat:send', async (data = {}, ack) => {
    try {
      const { orderId, content } = data;
      const cleanContent = typeof content === 'string' ? content.trim() : '';
      if (!orderId || !cleanContent || cleanContent.length > 2000) {
        throw Object.assign(new Error('Valid orderId and message content (1–2000 chars) are required'), {
          code: 'INVALID_MESSAGE',
        });
      }

      const order = await findOrderByIdentifier(orderId);
      const participantRole = assertOrderAccess(order, socket.user);

      const customerId = order.customer?._id || order.customer;
      const techUserId = order.technician?.user?._id || order.technician?.user;
      const receiverId = participantRole === ROLES.CUSTOMER ? techUserId : customerId;
      if (!receiverId) {
        throw Object.assign(new Error('Could not determine message receiver'), {
          code: 'RECEIVER_NOT_FOUND',
        });
      }

      const message = await Message.create({
        order: order._id,
        sender: socket.user._id,
        receiver: receiverId,
        senderRole: participantRole,
        content: cleanContent,
        messageType: 'text',
      });

      await message.populate('sender', 'fullName role avatarUrl');
      const formatted = formatMessage(message);

      io.to(getOrderRoom(order._id)).emit('chat:message', formatted);
      notifyOrderParticipants(order, {
        event: 'notification',
        type: 'NEW_CHAT_MESSAGE',
        titleAr: participantRole === ROLES.TECHNICIAN ? 'رسالة جديدة من الفني' : 'رسالة جديدة من العميل',
        bodyAr: formatted.content,
        extra: { messageId: formatted.id, senderRole: participantRole },
      });

      if (typeof ack === 'function') ack({ success: true, data: formatted });
    } catch (err) {
      ackError(ack, err);
    }
  });

  socket.on('chat:read', async (data = {}, ack) => {
    try {
      const { orderId } = data;
      if (!orderId) {
        throw Object.assign(new Error('orderId is required'), { code: 'ORDER_ID_REQUIRED' });
      }
      const order = await findOrderByIdentifier(orderId);
      assertOrderAccess(order, socket.user);

      const now = new Date();
      const result = await Message.updateMany(
        { order: order._id, receiver: socket.user._id, readAt: null },
        { $set: { readAt: now } }
      );

      if (result.modifiedCount > 0) {
        io.to(getOrderRoom(order._id)).emit('chat:readReceipt', {
          orderId: order._id,
          readBy: socket.user._id,
          readAt: now.toISOString(),
        });
      }

      if (typeof ack === 'function') ack({ success: true, markedCount: result.modifiedCount });
    } catch (err) {
      ackError(ack, err);
    }
  });
};

module.exports = { registerOrderSocketHandlers };
