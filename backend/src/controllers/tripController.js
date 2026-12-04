const Trip = require('../models/Trip');
const { TRIP_STATUS } = require('../models/Trip');
const Vehicle = require('../models/Vehicle');
const AppError = require('../utils/AppError');
const { uploadMeterPhoto, deleteMeterPhoto } = require('../services/cloudinaryService');
const { serializeTrip } = require('../utils/tripSerializer');

function parseOptionalNumber(rawValue) {
  if (rawValue === undefined || rawValue === null || String(rawValue).trim() === '') {
    return null;
  }
  const num = Number(rawValue);
  if (!Number.isFinite(num) || num < 0) {
    throw new AppError('Odometer reading must be a valid non-negative number.', 400, 'INVALID_ODOMETER');
  }
  return num;
}

async function submitExit(req, res, next) {
  let uploadedPhoto = null;
  try {
    const { vehicleId, destination, expectedReturnAt, exitKm, exitFuelReading } = req.body;

    const existingDriverTrip = await Trip.findOne({
      driver: req.driver._id,
      status: TRIP_STATUS.OUT,
    });
    if (existingDriverTrip) {
      return next(
        new AppError(
          'You already have an active trip. Complete Vehicle Entry before starting a new trip.',
          409,
          'ACTIVE_TRIP_EXISTS'
        )
      );
    }

    const vehicle = await Vehicle.findById(vehicleId);
    if (!vehicle || !vehicle.active) {
      return next(
        new AppError('Selected vehicle is not available or inactive.', 400, 'VEHICLE_UNAVAILABLE')
      );
    }

    const occupiedVehicleTrip = await Trip.findOne({
      vehicle: vehicle._id,
      status: TRIP_STATUS.OUT,
    });
    if (occupiedVehicleTrip) {
      return next(
        new AppError(
          'Selected vehicle is currently assigned to another active trip.',
          409,
          'VEHICLE_OCCUPIED'
        )
      );
    }

    const parsedExpectedReturn = new Date(expectedReturnAt);
    if (Number.isNaN(parsedExpectedReturn.getTime())) {
      return next(new AppError('Invalid expected return date/time.', 400, 'VALIDATION_ERROR'));
    }

    const parsedExitKm = parseOptionalNumber(exitKm);
    const cleanedFuel = exitFuelReading ? String(exitFuelReading).trim() : null;

    uploadedPhoto = await uploadMeterPhoto(req.file.buffer, 'fleetreport/exit');

    const serverExitTime = new Date();
    const createdTrip = await Trip.create({
      driver: req.driver._id,
      vehicle: vehicle._id,
      destination: String(destination).trim(),
      expectedReturnAt: parsedExpectedReturn,
      exitAt: serverExitTime,
      exitPhotoUrl: uploadedPhoto.url,
      exitPhotoPublicId: uploadedPhoto.publicId,
      exitKm: parsedExitKm,
      exitFuelReading: cleanedFuel,
      exitReadingVerified: false,
      status: TRIP_STATUS.OUT,
    });

    const populatedTrip = await Trip.findById(createdTrip._id)
      .populate('driver', 'driverId name')
      .populate('vehicle', 'registrationNumber vehicleName');

    return res.status(201).json({
      success: true,
      data: {
        trip: serializeTrip(populatedTrip),
      },
    });
  } catch (err) {
    if (uploadedPhoto && uploadedPhoto.publicId) {
      await deleteMeterPhoto(uploadedPhoto.publicId);
    }
    return next(err);
  }
}

async function getActiveTrip(req, res, next) {
  try {
    const activeTrip = await Trip.findOne({
      driver: req.driver._id,
      status: TRIP_STATUS.OUT,
    })
      .populate('driver', 'driverId name')
      .populate('vehicle', 'registrationNumber vehicleName');

    const recentTrip = await Trip.findOne({
      driver: req.driver._id,
      status: TRIP_STATUS.COMPLETED,
    })
      .sort({ entryAt: -1, createdAt: -1 })
      .populate('driver', 'driverId name')
      .populate('vehicle', 'registrationNumber vehicleName');

    return res.status(200).json({
      success: true,
      data: {
        activeTrip: activeTrip ? serializeTrip(activeTrip) : null,
        recentTrip: recentTrip ? serializeTrip(recentTrip) : null,
      },
    });
  } catch (err) {
    return next(err);
  }
}

async function submitEntry(req, res, next) {
  let uploadedPhoto = null;
  try {
    const { entryKm, entryFuelReading } = req.body;

    const activeTrip = await Trip.findOne({
      driver: req.driver._id,
      status: TRIP_STATUS.OUT,
    });

    if (!activeTrip) {
      return next(
        new AppError('No active trip found to complete.', 404, 'NO_ACTIVE_TRIP')
      );
    }

    const parsedEntryKm = parseOptionalNumber(entryKm);
    if (
      parsedEntryKm !== null &&
      activeTrip.exitKm !== null &&
      parsedEntryKm < activeTrip.exitKm
    ) {
      return next(
        new AppError(
          'Entry odometer reading cannot be less than exit odometer reading.',
          400,
          'INVALID_ODOMETER'
        )
      );
    }

    const cleanedFuel = entryFuelReading ? String(entryFuelReading).trim() : null;
    uploadedPhoto = await uploadMeterPhoto(req.file.buffer, 'fleetreport/entry');

    const serverEntryTime = new Date();
    // Manual driver entry readings remain unverified until supervisor verification.
    const entryReadingVerified = false;
    const canComputeVerifiedDistance =
      Boolean(activeTrip.exitReadingVerified) &&
      entryReadingVerified &&
      activeTrip.exitKm !== null &&
      parsedEntryKm !== null;

    const updatedTrip = await Trip.findOneAndUpdate(
      {
        _id: activeTrip._id,
        driver: req.driver._id,
        status: TRIP_STATUS.OUT,
      },
      {
        $set: {
          entryAt: serverEntryTime,
          entryPhotoUrl: uploadedPhoto.url,
          entryPhotoPublicId: uploadedPhoto.publicId,
          entryKm: parsedEntryKm,
          entryFuelReading: cleanedFuel,
          entryReadingVerified,
          distanceKm: canComputeVerifiedDistance ? parsedEntryKm - activeTrip.exitKm : null,
          status: TRIP_STATUS.COMPLETED,
        },
      },
      { new: true }
    )
      .populate('driver', 'driverId name')
      .populate('vehicle', 'registrationNumber vehicleName');

    if (!updatedTrip) {
      await deleteMeterPhoto(uploadedPhoto.publicId);
      return next(
        new AppError('This trip has already been completed.', 409, 'DUPLICATE_ENTRY')
      );
    }

    return res.status(200).json({
      success: true,
      data: {
        trip: serializeTrip(updatedTrip),
      },
    });
  } catch (err) {
    if (uploadedPhoto && uploadedPhoto.publicId) {
      await deleteMeterPhoto(uploadedPhoto.publicId);
    }
    return next(err);
  }
}

async function getTripById(req, res, next) {
  try {
    const trip = await Trip.findById(req.params.id)
      .populate('driver', 'driverId name')
      .populate('vehicle', 'registrationNumber vehicleName');

    if (!trip) {
      return next(new AppError('Trip not found.', 404, 'TRIP_NOT_FOUND'));
    }

    const tripDriverId = trip.driver && trip.driver._id
      ? trip.driver._id.toString()
      : String(trip.driver);

    if (tripDriverId !== req.driver._id.toString()) {
      return next(
        new AppError('You are not authorized to view this trip.', 403, 'FORBIDDEN')
      );
    }

    return res.status(200).json({
      success: true,
      data: {
        trip: serializeTrip(trip),
      },
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  submitExit,
  getActiveTrip,
  submitEntry,
  getTripById,
};
