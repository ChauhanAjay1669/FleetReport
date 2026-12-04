const mongoose = require('mongoose');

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

vehicleSchema.methods.toSafeJSON = function toSafeJSON() {
  return {
    id: this._id.toString(),
    registrationNumber: this.registrationNumber,
    vehicleName: this.vehicleName,
    active: this.active,
  };
};

module.exports = mongoose.model('Vehicle', vehicleSchema);
