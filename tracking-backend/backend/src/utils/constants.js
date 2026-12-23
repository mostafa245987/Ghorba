const ROLES = Object.freeze({
  CUSTOMER: 'customer',
  TECHNICIAN: 'technician',
  SUPPORT: 'support',
  ADMIN: 'admin',
});

const ORDER_STATUSES = Object.freeze({
  CONFIRMED: 'confirmed',
  ON_THE_WAY: 'on_the_way',
  INSPECTION: 'inspection',
  COMPLETED: 'completed',
  CANCELLED: 'cancelled',
});

const ORDER_STAGE_INDEX = Object.freeze({
  [ORDER_STATUSES.CONFIRMED]: 0,
  [ORDER_STATUSES.ON_THE_WAY]: 1,
  [ORDER_STATUSES.INSPECTION]: 2,
  [ORDER_STATUSES.COMPLETED]: 3,
  [ORDER_STATUSES.CANCELLED]: -1,
});

const ACTIVE_STAGE_LIST = Object.freeze([
  ORDER_STATUSES.CONFIRMED,
  ORDER_STATUSES.ON_THE_WAY,
  ORDER_STATUSES.INSPECTION,
  ORDER_STATUSES.COMPLETED,
]);

// Allowed forward status transitions for technicians/admins
const ALLOWED_STATUS_TRANSITIONS = Object.freeze({
  [ORDER_STATUSES.CONFIRMED]: [ORDER_STATUSES.ON_THE_WAY, ORDER_STATUSES.CANCELLED],
  [ORDER_STATUSES.ON_THE_WAY]: [ORDER_STATUSES.INSPECTION, ORDER_STATUSES.CANCELLED],
  [ORDER_STATUSES.INSPECTION]: [ORDER_STATUSES.COMPLETED],
  [ORDER_STATUSES.COMPLETED]: [],
  [ORDER_STATUSES.CANCELLED]: [],
});

// Statuses in which a customer can cancel free of charge (before technician arrives)
const CANCELLABLE_STATUSES = Object.freeze([
  ORDER_STATUSES.CONFIRMED,
  ORDER_STATUSES.ON_THE_WAY,
]);

const STAGE_METADATA = Object.freeze({
  [ORDER_STATUSES.CONFIRMED]: {
    stepIndex: 0,
    title: 'تم تأكيد الطلب وقبوله من الفني',
    subtitle: 'تم حجز الموعد وتخصيص الفني الأقرب لمحيط سكنك.',
    englishTitle: 'Order confirmed and accepted by technician',
  },
  [ORDER_STATUSES.ON_THE_WAY]: {
    stepIndex: 1,
    title: 'الفني في الطريق إليك الآن',
    subtitle: 'يقود سكوتر لنقل الأدوات وسيتصل بك فور توقفه أمام العمارة.',
    englishTitle: 'Technician is on the way',
  },
  [ORDER_STATUSES.INSPECTION]: {
    stepIndex: 2,
    title: 'المعاينة وتحديد تكلفة الصيانة',
    subtitle: 'فحص العطل بحضورك وتدوين التكلفة الصريحة بالكامل قبل البدء.',
    englishTitle: 'Inspection and repair cost estimation',
  },
  [ORDER_STATUSES.COMPLETED]: {
    stepIndex: 3,
    title: 'إتمام الإصلاح، الفاتورة والضمان',
    subtitle: 'إصدار فاتورة إلكترونية موثقة عبر تطبيق مغترب مع إمكانية الدفع الرقمي.',
    englishTitle: 'Repair completed, invoice, and warranty',
  },
  [ORDER_STATUSES.CANCELLED]: {
    stepIndex: -1,
    title: 'تم إلغاء الطلب',
    subtitle: 'تم إلغاء الطلب قبل وصول الفني لموقعك.',
    englishTitle: 'Order cancelled',
  },
});

const SUPPORTED_PAYMENT_METHODS = Object.freeze([
  {
    code: 'cash',
    labelAr: 'كاش',
    labelEn: 'Cash',
    descriptionAr: 'الدفع نقداً للفني بعد إتمام الصيانة وإصدار الفاتورة',
    enabled: true,
    requiresOnlineProvider: false,
  },
  {
    code: 'instapay_wallet',
    labelAr: 'إنستاباي / محفظة',
    labelEn: 'InstaPay / Mobile Wallet',
    descriptionAr: 'تحويل فوري عبر إنستاباي أو محفظة إلكترونية بعد تأكيد الفاتورة',
    enabled: true,
    requiresOnlineProvider: true,
  },
]);

const SUPPORT_STATUSES = Object.freeze({
  OPEN: 'open',
  IN_PROGRESS: 'in_progress',
  RESOLVED: 'resolved',
  CLOSED: 'closed',
});

const SUPPORT_CATEGORIES = Object.freeze([
  'technician_delay',
  'pricing_dispute',
  'safety_concern',
  'service_quality',
  'cancellation_issue',
  'other',
]);

module.exports = {
  ROLES,
  ORDER_STATUSES,
  ORDER_STAGE_INDEX,
  ACTIVE_STAGE_LIST,
  ALLOWED_STATUS_TRANSITIONS,
  CANCELLABLE_STATUSES,
  STAGE_METADATA,
  SUPPORTED_PAYMENT_METHODS,
  SUPPORT_STATUSES,
  SUPPORT_CATEGORIES,
};
