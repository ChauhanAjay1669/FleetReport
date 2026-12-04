const mongoose = require('mongoose');

const TRIP_STATUS = {
  OUT: 'OUT',
  COMPLETED: 'COMPLETED',
};

const tripSchema = new mongoose.Schema(
  {
    driver: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Driver',
      required: true,
    },
    vehicle: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Vehicle',
      required: true,
    },
    destination: {
      type: String,
      required: true,
      trim: true,
      maxlength: 200,
    },
    expectedReturnAt: {
      type: Date,
      required: true,
    },
    exitAt: {
      type: Date,
      required: true,
    },
    exitPhotoUrl: {
      type: String,
      required: true,
    },
    exitPhotoPublicId: {
      type: String,
      required: true,
    },
    exitKm: {
      type: Number,
      min: 0,
      default: null,
    },
    exitFuelReading: {
      type: String,
      trim: true,
      maxlength: 40,
      default: null,
    },
    exitReadingVerified: {
      type: Boolean,
      default: false,
    },
    entryAt: {
      type: Date,
      default: null,
    },
    entryPhotoUrl: {
      type: String,
      default: null,
    },
    entryPhotoPublicId: {
      type: String,
      default: null,
    },
    entryKm: {
      type: Number,
      min: 0,
      default: null,
    },
    entryFuelReading: {
      type: String,
      trim: true,
      maxlength: 40,
      default: null,
    },
    entryReadingVerified: {
      type: Boolean,
      default: false,
    },
    distanceKm: {
      type: Number,
      min: 0,
      default: null,
    },
    status: {
      type: String,
      enum: Object.values(TRIP_STATUS),
      default: TRIP_STATUS.OUT,
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

// Atomic DB-level enforcement: one active (OUT) trip per driver and per vehicle.
tripSchema.index(
  { driver: 1 },
  { unique: true, partialFilterExpression: { status: TRIP_STATUS.OUT } }
);
tripSchema.index(
  { vehicle: 1 },
  { unique: true, partialFilterExpression: { status: TRIP_STATUS.OUT } }
);
tripSchema.index({ driver: 1, createdAt: -1 });

module.exports = mongoose.model('Trip', tripSchema);
module.exports.TRIP_STATUS = TRIP_STATUS;
