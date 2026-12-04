const Vehicle = require('../models/Vehicle');
const { VEHICLE_STATUS, normalizeRegistration } = require('../models/Vehicle');
const Trip = require('../models/Trip');
const { TRIP_STATUS } = require('../models/Trip');
const AppError = require('../utils/AppError');

async function getAvailableVehicles(req, res, next) {
  try {
    const occupiedVehicleIds = await Trip.distinct('vehicle', {
      status: TRIP_STATUS.OUT,
    });

    const filter = {
      active: true,
      $and: [
        {
          $or: [
            { status: VEHICLE_STATUS.AVAILABLE },
            { status: { $exists: false } },
          ],
        },
      ],
      _id: { $nin: occupiedVehicleIds },
    };

    const q = String(req.query.q || '').trim();
    if (q) {
      const escaped = q.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const regex = new RegExp(escaped, 'i');
      filter.$and.push({
        $or: [{ registrationNumber: regex }, { vehicleName: regex }],
      });
    }

    const vehicles = await Vehicle.find(filter).sort({ registrationNumber: 1 });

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

async function createVehicle(req, res, next) {
  try {
    const registrationNumber = normalizeRegistration(req.body.registrationNumber);
    const vehicleName = String(req.body.vehicleName || '').trim();

    const existing = await Vehicle.findOne({ registrationNumber });
    if (existing) {
      return next(
        new AppError(
          'Vehicle number already exists in the shared fleet list.',
          409,
          'VEHICLE_EXISTS'
        )
      );
    }

    const vehicle = await Vehicle.create({
      registrationNumber,
      vehicleName,
      active: true,
    });

    return res.status(201).json({
      success: true,
      data: {
        vehicle: vehicle.toSafeJSON(),
      },
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = { getAvailableVehicles, createVehicle };
