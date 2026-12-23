const mongoose = require('mongoose');
const { SUPPORT_STATUSES, SUPPORT_CATEGORIES } = require('../utils/constants');

const supportRequestSchema = new mongoose.Schema(
  {
    ticketNumber: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      index: true,
    },
    order: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Order',
      required: [true, 'Support request must be linked to an order'],
      index: true,
    },
    customer: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'Customer is required'],
      index: true,
    },
    assignedAgent: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    neighborhood: {
      type: String,
      trim: true,
      default: 'المعادي',
    },
    category: {
      type: String,
      enum: SUPPORT_CATEGORIES,
      default: 'other',
    },
    subject: {
      type: String,
      required: [true, 'Subject is required'],
      trim: true,
      minlength: [3, 'Subject must be at least 3 characters'],
      maxlength: [160, 'Subject must not exceed 160 characters'],
    },
    description: {
      type: String,
      required: [true, 'Issue description is required'],
      trim: true,
      minlength: [5, 'Description must be at least 5 characters'],
      maxlength: [2000, 'Description must not exceed 2000 characters'],
    },
    priority: {
      type: String,
      enum: ['low', 'medium', 'high', 'urgent'],
      default: 'high',
    },
    status: {
      type: String,
      enum: Object.values(SUPPORT_STATUSES),
      default: SUPPORT_STATUSES.OPEN,
      index: true,
    },
    resolutionNote: {
      type: String,
      trim: true,
      default: '',
      maxlength: 1000,
    },
    resolvedAt: {
      type: Date,
      default: null,
    },
  },
  {
    timestamps: true,
    toJSON: {
      transform: (_doc, ret) => {
        delete ret.__v;
        return ret;
      },
    },
  }
);

supportRequestSchema.index({ order: 1, createdAt: -1 });
supportRequestSchema.index({ customer: 1, status: 1 });

module.exports = mongoose.model('SupportRequest', supportRequestSchema);
