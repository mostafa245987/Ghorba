const mongoose = require('mongoose');

const geoPointSchema = new mongoose.Schema(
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

const technicianSchema = new mongoose.Schema(
  {
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'Technician must be linked to a user account'],
      unique: true,
      index: true,
    },
    displayName: {
      type: String,
      required: [true, 'Display name is required'],
      trim: true,
      maxlength: 100,
    },
    phone: {
      type: String,
      required: [true, 'Phone number is required'],
      trim: true,
      match: [/^\+?[0-9]{10,15}$/, 'Please provide a valid phone number'],
    },
    title: {
      type: String,
      required: true,
      trim: true,
      maxlength: 120,
      default: 'سباكة وكهرباء معتمد',
    },
    skills: {
      type: [String],
      required: true,
      validate: {
        validator: (arr) => Array.isArray(arr) && arr.length > 0,
        message: 'Technician must have at least one skill',
      },
    },
    bio: {
      type: String,
      trim: true,
      maxlength: 500,
      default: '',
    },
    neighborhood: {
      type: String,
      trim: true,
      default: 'المعادي',
    },
    rating: {
      type: Number,
      default: 5.0,
      min: [0, 'Rating cannot be below 0'],
      max: [5, 'Rating cannot exceed 5'],
    },
    reviewsCount: {
      type: Number,
      default: 0,
      min: 0,
    },
    completedJobsCount: {
      type: Number,
      default: 0,
      min: 0,
    },
    vehicleType: {
      type: String,
      enum: ['scooter', 'motorcycle', 'car', 'van', 'on_foot'],
      default: 'scooter',
    },
    nationalIdVerified: {
      type: Boolean,
      default: false,
    },
    isAvailable: {
      type: Boolean,
      default: true,
      index: true,
    },
    profileImageUrl: {
      type: String,
      default: null,
      trim: true,
    },
    currentLocation: {
      type: geoPointSchema,
      default: () => ({ type: 'Point', coordinates: [31.2621, 29.9628] }),
    },
    lastLocationUpdatedAt: {
      type: Date,
      default: Date.now,
    },
  },
  {
    timestamps: true,
    toJSON: {
      virtuals: true,
      transform: (_doc, ret) => {
        delete ret.__v;
        return ret;
      },
    },
    toObject: { virtuals: true },
  }
);

technicianSchema.index({ currentLocation: '2dsphere' });
technicianSchema.index({ skills: 1, isAvailable: 1 });

technicianSchema.virtual('latitude').get(function getLat() {
  return this.currentLocation?.coordinates?.[1] ?? null;
});

technicianSchema.virtual('longitude').get(function getLng() {
  return this.currentLocation?.coordinates?.[0] ?? null;
});

module.exports = mongoose.model('Technician', technicianSchema);
