const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { sendSuccess } = require('../utils/response');
const { ROLES, ORDER_STATUSES, SUPPORTED_PAYMENT_METHODS } = require('../utils/constants');
const { findOrderByIdentifier, assertOrderAccess, recalculateInvoice } = require('../services/order.service');
const { notifyOrderParticipants } = require('../services/notification.service');

/**
 * GET /api/orders/:id/invoice
 * Returns inspection fee (50 EGP), payment methods, repair estimate/final cost,
 * invoice breakdown, and warranty info (14 days).
 */
const getOrderInvoice = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  assertOrderAccess(order, req.user);

  const payload = {
    orderId: order._id,
    orderNumber: order.orderNumber,
    status: order.status,
    pricing: {
      ...order.pricing.toObject(),
      inspectionFeeFormattedAr: `${order.pricing.inspectionFeeEgp} ج.م`,
      inspectionFeeNoteAr: '(تُخصم تلقائياً من قيمة الفاتورة النهائية في حال تم الإصلاح)',
    },
    paymentMethods: SUPPORTED_PAYMENT_METHODS,
    paymentIntegrationNote:
      'Online payment processing (InstaPay/Wallet gateway) is not wired to a live provider in this build. Payment status records selection only.',
    invoice: order.invoice,
    warranty: order.warranty,
    consumerProtectionAr:
      'يُمنع على الفني البدء في أي عمل صيانة أو تركيب قطع غيار قبل إعلامك بتكلفتها وتسجيلها في شاشة التطبيق وموافقتك الصريحة عليها أولاً.',
    technicianName: order.technician?.displayName || null,
    customerName: order.customer?.fullName || null,
  };

  return sendSuccess(res, 200, 'تم جلب ملخص التكلفة والفاتورة / Invoice retrieved', payload);
});

/**
 * PATCH /api/orders/:id/invoice
 * Technicians/admins submit repair estimate & invoice items; customers can select payment method
 * or approve the recorded cost estimate.
 */
const updateOrderInvoice = asyncHandler(async (req, res) => {
  const order = await findOrderByIdentifier(req.params.id);
  const participantRole = assertOrderAccess(order, req.user);

  if (order.status === ORDER_STATUSES.CANCELLED) {
    throw new ApiError(409, 'لا يمكن تعديل فاتورة لطلب ملغى / Cannot modify invoice for a cancelled order', {
      code: 'ORDER_CANCELLED',
    });
  }

  const {
    estimatedRepairCostEgp,
    partsCostEgp,
    laborCostEgp,
    discountEgp,
    selectedPaymentMethod,
    approveEstimate,
    items,
    notes,
  } = req.body;

  if (participantRole === ROLES.TECHNICIAN || participantRole === ROLES.ADMIN) {
    if (estimatedRepairCostEgp !== undefined) {
      order.pricing.estimatedRepairCostEgp = Number(estimatedRepairCostEgp);
    }
    if (partsCostEgp !== undefined) {
      order.pricing.partsCostEgp = Number(partsCostEgp);
    }
    if (laborCostEgp !== undefined) {
      order.pricing.laborCostEgp = Number(laborCostEgp);
    }
    recalculateInvoice(order, { items, discountEgp, notes });
  }

  if (selectedPaymentMethod !== undefined) {
    order.pricing.selectedPaymentMethod = selectedPaymentMethod;
    order.pricing.paymentStatus =
      selectedPaymentMethod === 'cash' ? 'pending' : 'awaiting_transfer';
  }

  if (approveEstimate === true && (participantRole === ROLES.CUSTOMER || participantRole === ROLES.ADMIN)) {
    order.pricing.customerApprovedCostAt = new Date();
  }

  await order.save();

  const paymentMethodInfo = SUPPORTED_PAYMENT_METHODS.find(
    (m) => m.code === order.pricing.selectedPaymentMethod
  );
  const notificationBody =
    order.invoice.totalPayableEgp > 0
      ? `إجمالي الفاتورة المستحق: ${order.invoice.totalPayableEgp} ج.م`
      : paymentMethodInfo
        ? `تم اختيار طريقة الدفع: ${paymentMethodInfo.labelAr}`
        : 'تم تحديث بيانات التكلفة للطلب';

  notifyOrderParticipants(order, {
    event: 'order:invoiceUpdated',
    type: 'INVOICE_UPDATED',
    titleAr: 'تم تحديث تفاصيل التكلفة والفاتورة',
    bodyAr: notificationBody,
    extra: { pricing: order.pricing, invoice: order.invoice },
  });

  return sendSuccess(res, 200, 'تم تحديث الفاتورة بنجاح / Invoice updated', {
    orderId: order._id,
    orderNumber: order.orderNumber,
    pricing: order.pricing,
    invoice: order.invoice,
    warranty: order.warranty,
  });
});

module.exports = { getOrderInvoice, updateOrderInvoice };
