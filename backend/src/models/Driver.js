const mongoose = require('mongoose');

const DRIVER_ROLES = {
  DRIVER: 'driver',
  ADMIN: 'admin',
};

const DRIVER_STATUS = {
  PENDING: 'PENDING',
  APPROVED: 'APPROVED',
  REJECTED: 'REJECTED',
  SUSPENDED: 'SUSPENDED',
};

const driverSchema = new mongoose.Schema(
  {
    driverId: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      uppercase: true,
      maxlength: 32,
    },
    name: {
      type: String,
      required: true,
      trim: true,
      maxlength: 100,
    },
    phone: {
      type: String,
      trim: true,
      maxlength: 20,
      default: null,
    },
    pinHash: {
      type: String,
      required: true,
      select: false,
    },
    role: {
      type: String,
      enum: Object.values(DRIVER_ROLES),
      default: DRIVER_ROLES.DRIVER,
      index: true,
    },
    status: {
      type: String,
      enum: Object.values(DRIVER_STATUS),
      default: DRIVER_STATUS.PENDING,
      index: true,
    },
    approvedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Driver',
      default: null,
    },
    approvedAt: {
      type: Date,
      default: null,
    },
    rejectionReason: {
      type: String,
      trim: true,
      maxlength: 300,
      default: null,
    },
    lastLoginAt: {
      type: Date,
      default: null,
    },
    failedLoginAttempts: {
      type: Number,
      default: 0,
    },
    lockUntil: {
      type: Date,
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

driverSchema.methods.toSafeJSON = function toSafeJSON() {
  return {
    id: this._id.toString(),
    driverId: this.driverId,
    name: this.name,
    phone: this.phone ?? null,
    role: this.role || DRIVER_ROLES.DRIVER,
    status: this.status || DRIVER_STATUS.APPROVED,
    active: this.active,
    approvedAt: this.approvedAt ?? null,
    rejectionReason: this.rejectionReason ?? null,
    lastLoginAt: this.lastLoginAt ?? null,
  };
};

module.exports = mongoose.model('Driver', driverSchema);
module.exports.DRIVER_ROLES = DRIVER_ROLES;
module.exports.DRIVER_STATUS = DRIVER_STATUS;
