const mongoose = require('mongoose');

const VEHICLE_STATUS = {
  AVAILABLE: 'AVAILABLE',
  MAINTENANCE: 'MAINTENANCE',
  INACTIVE: 'INACTIVE',
};

function normalizeRegistration(value) {
  return String(value || '')
    .trim()
    .toUpperCase()
    .replace(/[\s-]+/g, '');
}

const vehicleSchema = new mongoose.Schema(
  {
    registrationNumber: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      uppercase: true,
      maxlength: 32,
    },
    vehicleName: {
      type: String,
      required: true,
      trim: true,
      maxlength: 100,
    },
    status: {
      type: String,
      enum: Object.values(VEHICLE_STATUS),
      default: VEHICLE_STATUS.AVAILABLE,
      index: true,
    },
    lastKnownKm: {
      type: Number,
      min: 0,
      default: null,
    },
    insuranceExpiry: {
      type: Date,
      default: null,
    },
    pucExpiry: {
      type: Date,
      default: null,
    },
    fitnessExpiry: {
      type: Date,
      default: null,
    },
    serviceDueKm: {
      type: Number,
      min: 0,
      default: null,
    },
    active: {
      type: Boolean,
      default: true,
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

vehicleSchema.pre('validate', function normalizeRegHook(next) {
  if (this.registrationNumber) {
    this.registrationNumber = normalizeRegistration(this.registrationNumber);
  }
  next();
});

vehicleSchema.methods.toSafeJSON = function toSafeJSON() {
  return {
    id: this._id.toString(),
    registrationNumber: this.registrationNumber,
    vehicleName: this.vehicleName,
    status: this.status || VEHICLE_STATUS.AVAILABLE,
    lastKnownKm: this.lastKnownKm ?? null,
    insuranceExpiry: this.insuranceExpiry ?? null,
    pucExpiry: this.pucExpiry ?? null,
    fitnessExpiry: this.fitnessExpiry ?? null,
    serviceDueKm: this.serviceDueKm ?? null,
    active: this.active,
  };
};

module.exports = mongoose.model('Vehicle', vehicleSchema);
module.exports.VEHICLE_STATUS = VEHICLE_STATUS;
module.exports.normalizeRegistration = normalizeRegistration;
