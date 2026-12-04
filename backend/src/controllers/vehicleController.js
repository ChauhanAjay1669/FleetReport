const Vehicle = require('../models/Vehicle');
const Trip = require('../models/Trip');
const { TRIP_STATUS } = require('../models/Trip');

async function getAvailableVehicles(_req, res, next) {
  try {
    const occupiedVehicleIds = await Trip.distinct('vehicle', {
      status: TRIP_STATUS.OUT,
    });

    const vehicles = await Vehicle.find({
      active: true,
      _id: { $nin: occupiedVehicleIds },
    }).sort({ registrationNumber: 1 });

    return res.status(200).json({
      success: true,
      data: {
        vehicles: vehicles.map((v) => v.toSafeJSON()),
      },
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = { getAvailableVehicles };
