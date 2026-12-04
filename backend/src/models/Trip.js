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
      maxlength: 500,
    },
    destinations: {
      type: [String],
      default: [],
    },
    expectedReturnAt: {
      type: Date,
      default: null,
    },
    exitAt: {
      type: Date,
      required: true,
    },
    exitPhotoUrl: {
      type: String,
      required: true,
    },
    exitPhotoUploadedAt: {
      type: Date,
      default: Date.now,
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
    startFuelLiters: {
      type: Number,
      min: 0,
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
    entryPhotoUploadedAt: {
      type: Date,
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
    endFuelLiters: {
      type: Number,
      min: 0,
      default: null,
    },
    suggestedAverage: {
      type: Number,
      min: 0,
      default: null,
    },
    manualAverage: {
      type: Number,
      min: 0,
      default: null,
    },
    attachments: {
      type: [
        {
          label: { type: String, required: true, trim: true, maxlength: 80 },
          photoUrl: { type: String, required: true },
          cloudinaryPublicId: { type: String, required: true },
          refuelLiters: { type: Number, min: 0, default: null },
          amountRs: { type: Number, min: 0, default: null },
          uploadedAt: { type: Date, default: Date.now },
        },
      ],
      default: [],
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
tripSchema.index({ status: 1, driver: 1 });
tripSchema.index({ status: 1, vehicle: 1 });
tripSchema.index({ driver: 1, exitAt: -1 });
tripSchema.index({ vehicle: 1, exitAt: -1 });

module.exports = mongoose.model('Trip', tripSchema);
module.exports.TRIP_STATUS = TRIP_STATUS;
