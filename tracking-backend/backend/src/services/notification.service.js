/**
 * Real-time notification dispatcher backed by Socket.IO.
 * External push providers (FCM / SMS / WhatsApp) are intentionally NOT faked;
 * connect your provider SDK inside `sendExternalPush` when configured.
 */
let ioInstance = null;

const setIO = (io) => {
  ioInstance = io;
};

const getIO = () => ioInstance;

const getOrderRoom = (orderId) => `order:${String(orderId)}`;
const getUserRoom = (userId) => `user:${String(userId)}`;

const emitToOrder = (orderId, event, payload) => {
  if (!ioInstance) return;
  ioInstance.to(getOrderRoom(orderId)).emit(event, payload);
};

const emitToUser = (userId, event, payload) => {
  if (!ioInstance || !userId) return;
  ioInstance.to(getUserRoom(userId)).emit(event, payload);
};

const notifyOrderParticipants = (order, { event = 'notification', type, titleAr, bodyAr, extra = {} }) => {
  const payload = {
    type,
    orderId: order._id,
    orderNumber: order.orderNumber,
    titleAr,
    bodyAr,
    timestamp: new Date().toISOString(),
    ...extra,
  };

  if (event !== 'notification') {
    emitToOrder(order._id, event, payload);
  }

  const customerUserId = order.customer?._id || order.customer;
  const techUserId = order.technician?.user?._id || order.technician?.user;
  emitToUser(customerUserId, 'notification', payload);
  emitToUser(techUserId, 'notification', payload);
};

module.exports = {
  setIO,
  getIO,
  getOrderRoom,
  getUserRoom,
  emitToOrder,
  emitToUser,
  notifyOrderParticipants,
};
