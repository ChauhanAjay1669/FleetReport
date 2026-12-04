const mongoose = require('mongoose');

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
    pinHash: {
      type: String,
      required: true,
      select: false,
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
    active: this.active,
  };
};

module.exports = mongoose.model('Driver', driverSchema);
