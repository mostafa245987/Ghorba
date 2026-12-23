const Message = require('../models/Message');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { sendSuccess } = require('../utils/response');
const { ROLES } = require('../utils/constants');
const { findOrderByIdentifier, assertOrderAccess } = require('../services/order.service');
const { emitToOrder, notifyOrderParticipants } = require('../services/notification.service');

const resolveReceiverId = (order, senderRole) => {
  const customerId = order.customer?._id || order.customer;
  const techUserId = order.technician?.user?._id || order.technician?.user;
  if (senderRole === ROLES.CUSTOMER) return techUserId;
  return customerId;
};

const formatMessage = (msg) => ({
  id: msg._id,
  orderId: msg.order,
  senderId: msg.sender?._id || msg.sender,
  senderName: msg.sender?.fullName || null,
  receiverId: msg.receiver?._id || msg.receiver,
  senderRole: msg.senderRole,
  content: msg.content,
  messageType: msg.messageType,
  readAt: msg.readAt,
  createdAt: msg.createdAt,
  updatedAt: msg.updatedAt,
});

/**
 * GET /api/orders/:id/messages
 */
const getOrderMessages = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  assertOrderAccess(order, req.user);

  const page = Number(req.query.page) || 1;
  const limit = Number(req.query.limit) || 50;
  const skip = (page - 1) * limit;

  const [messages, total, unreadCount] = await Promise.all([
    Message.find({ order: order._id })
      .sort({ createdAt: 1 })
      .skip(skip)
      .limit(limit)
      .populate('sender', 'fullName role avatarUrl'),
    Message.countDocuments({ order: order._id }),
    Message.countDocuments({ order: order._id, receiver: req.user._id, readAt: null }),
  ]);

  return sendSuccess(
    res,
    200,
    'تم جلب رسائل المحادثة / Messages retrieved',
    messages.map(formatMessage),
    {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
      unreadCount,
    }
  );
});

/**
 * POST /api/orders/:id/messages
 */
const sendOrderMessage = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  const participantRole = assertOrderAccess(order, req.user);

  const receiverId = resolveReceiverId(order, participantRole);
  if (!receiverId) {
    throw new ApiError(400, 'تعذر تحديد مستلم الرسالة / Could not determine message receiver', {
      code: 'RECEIVER_NOT_FOUND',
    });
  }

  const message = await Message.create({
    order: order._id,
    sender: req.user._id,
    receiver: receiverId,
    senderRole: participantRole,
    content: req.body.content.trim(),
    messageType: 'text',
  });

  await message.populate('sender', 'fullName role avatarUrl');
  const formatted = formatMessage(message);

  emitToOrder(order._id, 'chat:message', formatted);
  notifyOrderParticipants(order, {
    event: 'notification',
    type: 'NEW_CHAT_MESSAGE',
    titleAr: participantRole === ROLES.TECHNICIAN ? 'رسالة جديدة من الفني' : 'رسالة جديدة من العميل',
    bodyAr: formatted.content,
    extra: { messageId: formatted.id, senderRole: participantRole },
  });

  return sendSuccess(res, 201, 'تم إرسال الرسالة بنجاح / Message sent', formatted);
});

/**
 * PATCH /api/orders/:id/messages/read
 */
const markMessagesRead = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  assertOrderAccess(order, req.user);

  const now = new Date();
  const result = await Message.updateMany(
    { order: order._id, receiver: req.user._id, readAt: null },
    { $set: { readAt: now } }
  );

  if (result.modifiedCount > 0) {
    emitToOrder(order._id, 'chat:readReceipt', {
      orderId: order._id,
      readBy: req.user._id,
      readAt: now.toISOString(),
    });
  }

  return sendSuccess(res, 200, 'تم تحديث حالة القراءة / Messages marked as read', {
    markedCount: result.modifiedCount,
    readAt: now,
  });
});

module.exports = { getOrderMessages, sendOrderMessage, markMessagesRead, formatMessage };
