const mongoose = require('mongoose');
const {
  ORDER_STATUSES,
  STAGE_METADATA,
  SUPPORTED_PAYMENT_METHODS,
} = require('../utils/constants');
const { env } = require('../config/env');

const locationPointSchema = new mongoose.Schema(
  {
    type: {
      type: String,
      enum: ['Point'],
      default: 'Point',
    },
    coordinates: {
      type: [Number], // [longitude, latitude]
      required: true,
      validate: {
        validator: (coords) =>
          Array.isArray(coords) &&
          coords.length === 2 &&
          coords[0] >= -180 &&
          coords[0] <= 180 &&
          coords[1] >= -90 &&
          coords[1] <= 90,
        message: 'Coordinates must be [longitude, latitude]',
      },
    },
  },
  { _id: false }
);

const timelineEventSchema = new mongoose.Schema(
  {
    status: {
      type: String,
      enum: Object.values(ORDER_STATUSES),
      required: true,
    },
    title: {
      type: String,
      required: true,
      trim: true,
    },
    subtitle: {
      type: String,
      default: '',
      trim: true,
    },
    badgeText: {
      type: String,
      default: null,
      trim: true,
    },
    note: {
      type: String,
      default: '',
      trim: true,
    },
    timestamp: {
      type: Date,
      default: Date.now,
    },
    updatedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
  },
  { _id: false }
);

const invoiceItemSchema = new mongoose.Schema(
  {
    description: {
      type: String,
      required: true,
      trim: true,
      maxlength: 200,
    },
    quantity: {
      type: Number,
      default: 1,
      min: 1,
    },
    unitPriceEgp: {
      type: Number,
      required: true,
      min: 0,
    },
    totalEgp: {
      type: Number,
      required: true,
      min: 0,
    },
  },
  { _id: false }
);

const orderSchema = new mongoose.Schema(
  {
    orderNumber: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      index: true,
    },
    customer: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'Customer is required'],
      index: true,
    },
    technician: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Technician',
      required: [true, 'Technician is required'],
      index: true,
    },
    serviceCategory: {
      type: String,
      required: true,
      trim: true,
      default: 'سباكة وكهرباء',
    },
    orderType: {
      type: String,
      enum: ['emergency', 'scheduled'],
      default: 'emergency',
    },
    orderTypeLabel: {
      type: String,
      default: 'طلب صيانة طارئة',
      trim: true,
    },
    issueDescription: {
      type: String,
      trim: true,
      maxlength: 1000,
      default: '',
    },
    status: {
      type: String,
      enum: Object.values(ORDER_STATUSES),
      default: ORDER_STATUSES.CONFIRMED,
      index: true,
    },
    // Protected verification code: excluded from default queries and returned ONLY
    // to the authenticated customer who owns this order.
    securityCode: {
      type: String,
      required: true,
      trim: true,
      select: false,
    },
    securityCodeVerifiedAt: {
      type: Date,
      default: null,
    },
    customerAddress: {
      label: { type: String, required: true, trim: true, default: 'ش 10' },
      street: { type: String, trim: true, default: 'شارع 10' },
      neighborhood: { type: String, required: true, trim: true, default: 'المعادي' },
      city: { type: String, trim: true, default: 'القاهرة' },
      building: { type: String, trim: true, default: '' },
      apartment: { type: String, trim: true, default: '' },
      notes: { type: String, trim: true, default: '' },
    },
    customerLocation: {
      type: locationPointSchema,
      required: true,
    },
    technicianLocation: {
      type: locationPointSchema,
      required: true,
    },
    technicianLocationUpdatedAt: {
      type: Date,
      default: Date.now,
    },
    distanceMeters: {
      type: Number,
      default: null,
      min: 0,
    },
    etaMinutes: {
      type: Number,
      default: null,
      min: 0,
    },
    estimatedArrivalAt: {
      type: Date,
      default: null,
    },
    timeline: {
      type: [timelineEventSchema],
      default: [],
    },
    pricing: {
      currency: {
        type: String,
        default: 'EGP',
      },
      currencyLabelAr: {
        type: String,
        default: 'ج.م',
      },
      inspectionFeeEgp: {
        type: Number,
        default: () => env.defaultInspectionFeeEgp,
        min: 0,
      },
      inspectionFeeDeductedOnRepair: {
        type: Boolean,
        default: true,
      },
      estimatedRepairCostEgp: {
        type: Number,
        default: null,
        min: 0,
      },
      partsCostEgp: {
        type: Number,
        default: 0,
        min: 0,
      },
      laborCostEgp: {
        type: Number,
        default: 0,
        min: 0,
      },
      discountEgp: {
        type: Number,
        default: 0,
        min: 0,
      },
      finalRepairCostEgp: {
        type: Number,
        default: null,
        min: 0,
      },
      customerApprovedCostAt: {
        type: Date,
        default: null,
      },
      paymentMethods: {
        type: [String],
        default: () => SUPPORTED_PAYMENT_METHODS.map((m) => m.code),
      },
      selectedPaymentMethod: {
        type: String,
        enum: ['cash', 'instapay_wallet', null],
        default: null,
      },
      paymentStatus: {
        type: String,
        enum: ['pending', 'awaiting_transfer', 'paid', 'waived'],
        default: 'pending',
      },
    },
    invoice: {
      invoiceNumber: {
        type: String,
        default: null,
        trim: true,
      },
      issuedAt: {
        type: Date,
        default: null,
      },
      items: {
        type: [invoiceItemSchema],
        default: [],
      },
      subtotalEgp: {
        type: Number,
        default: 0,
        min: 0,
      },
      inspectionFeeDeductionEgp: {
        type: Number,
        default: 0,
        min: 0,
      },
      discountEgp: {
        type: Number,
        default: 0,
        min: 0,
      },
      totalPayableEgp: {
        type: Number,
        default: 0,
        min: 0,
      },
      notes: {
        type: String,
        default: '',
        trim: true,
      },
    },
    warranty: {
      durationDays: {
        type: Number,
        default: () => env.defaultWarrantyDays,
        min: 0,
      },
      labelAr: {
        type: String,
        default: () => `ضمان ${env.defaultWarrantyDays} يوم`,
      },
      startsAt: {
        type: Date,
        default: null,
      },
      expiresAt: {
        type: Date,
        default: null,
      },
      termsAr: {
        type: String,
        default: 'يشمل الضمان أعمال الصيانة وقطع الغيار المذكورة في الفاتورة الإلكترونية ضد عيوب التركيب.',
      },
    },
    cancellation: {
      isCancelled: {
        type: Boolean,
        default: false,
      },
      cancelledAt: {
        type: Date,
        default: null,
      },
      cancelledBy: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        default: null,
      },
      cancelledByRole: {
        type: String,
        enum: ['customer', 'technician', 'admin', null],
        default: null,
      },
      reason: {
        type: String,
        default: '',
        trim: true,
        maxlength: 500,
      },
      feeAppliedEgp: {
        type: Number,
        default: 0,
        min: 0,
      },
    },
    supportSupervisor: {
      areaLabelAr: {
        type: String,
        default: 'مشرف دعم حي المعادي جاهز للتواصل فوراً.',
      },
      isOnline: {
        type: Boolean,
        default: true,
      },
    },
  },
  {
    timestamps: true,
    toJSON: {
      transform: (_doc, ret) => {
        delete ret.securityCode;
        delete ret.__v;
        return ret;
      },
    },
    toObject: {
      transform: (_doc, ret) => {
        delete ret.__v;
        return ret;
      },
    },
  }
);

orderSchema.index({ customerLocation: '2dsphere' });
orderSchema.index({ technicianLocation: '2dsphere' });
orderSchema.index({ customer: 1, createdAt: -1 });
orderSchema.index({ technician: 1, status: 1 });

orderSchema.methods.appendTimelineEvent = function appendTimelineEvent(
  status,
  { badgeText = null, note = '', updatedBy = null, timestamp = new Date() } = {}
) {
  const meta = STAGE_METADATA[status];
  this.timeline.push({
    status,
    title: meta ? meta.title : status,
    subtitle: meta ? meta.subtitle : '',
    badgeText,
    note,
    updatedBy,
    timestamp,
  });
};

module.exports = mongoose.model('Order', orderSchema);
