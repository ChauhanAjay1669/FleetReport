const Trip = require('../models/Trip');
const { TRIP_STATUS } = require('../models/Trip');
const Vehicle = require('../models/Vehicle');
const Attendance = require('../models/Attendance');
const { ATTENDANCE_STATUS } = require('../models/Attendance');
const { config } = require('../config/env');
const { getIstDateKey } = require('../utils/istDate');
const AppError = require('../utils/AppError');
const { uploadMeterPhoto, deleteMeterPhoto } = require('../services/cloudinaryService');
const { serializeTrip } = require('../utils/tripSerializer');

const MAX_CLOCK_SKEW_MS = 24 * 60 * 60 * 1000;

function isFutureBeyondSkew(date) {
  return date.getTime() > Date.now() + MAX_CLOCK_SKEW_MS;
}

function parseExtraMeta(rawMeta) {
  if (!rawMeta) return [];
  try {
    const parsed = typeof rawMeta === 'string' ? JSON.parse(rawMeta) : rawMeta;
    if (!Array.isArray(parsed)) return [];
    return parsed.map((item) => ({
      label: item?.label ? String(item.label).trim() : '',
      refuelLiters:
        item?.refuelLiters !== undefined && item?.refuelLiters !== null && item?.refuelLiters !== ''
          ? Number(item.refuelLiters)
          : null,
      amountRs:
        item?.amountRs !== undefined && item?.amountRs !== null && item?.amountRs !== ''
          ? Number(item.amountRs)
          : null,
    }));
  } catch {
    return [];
  }
}

function parseOptionalNumber(rawValue, errorMessage = 'Reading must be a valid non-negative number.') {
  if (rawValue === undefined || rawValue === null || String(rawValue).trim() === '') {
    return null;
  }
  const num = Number(rawValue);
  if (!Number.isFinite(num) || num < 0) {
    throw new AppError(errorMessage, 400, 'INVALID_ODOMETER');
  }
  return num;
}

function parseDestinations(rawDestinations, rawDestination) {
  let list = [];
  if (Array.isArray(rawDestinations)) {
    list = rawDestinations;
  } else if (typeof rawDestinations === 'string' && rawDestinations.trim()) {
    const trimmed = rawDestinations.trim();
    if (trimmed.startsWith('[')) {
      try {
        const parsed = JSON.parse(trimmed);
        if (Array.isArray(parsed)) list = parsed;
      } catch {
        list = [trimmed];
      }
    } else {
      list = trimmed.split(',').map((s) => s.trim());
    }
  } else if (rawDestination && String(rawDestination).trim()) {
    list = [String(rawDestination).trim()];
  }

  return list
    .map((s) => String(s || '').trim())
    .filter(Boolean)
    .slice(0, 10);
}

function parseExtraLabels(rawLabels) {
  if (!rawLabels) return [];
  if (Array.isArray(rawLabels)) {
    return rawLabels.map((s) => String(s || '').trim());
  }
  if (typeof rawLabels === 'string') {
    const trimmed = rawLabels.trim();
    if (trimmed.startsWith('[')) {
      try {
        const parsed = JSON.parse(trimmed);
        if (Array.isArray(parsed)) {
          return parsed.map((s) => String(s || '').trim());
        }
      } catch {
        return [trimmed];
      }
    }
    return [trimmed];
  }
  return [];
}

async function submitExit(req, res, next) {
  let uploadedPhoto = null;
  try {
    const {
      vehicleId,
      destination,
      destinations: rawDestinations,
      expectedReturnAt,
      exitAt,
      exitKm,
      exitFuelReading,
      startFuelLiters,
    } = req.body;

    const destinations = parseDestinations(rawDestinations, destination);
    if (destinations.length === 0) {
      return next(new AppError('At least one destination is required.', 400, 'VALIDATION_ERROR'));
    }

    if (config.requireAttendanceForTrip && req.driver.role !== 'admin') {
      const todayKey = getIstDateKey();
      const todayAttendance = await Attendance.findOne({
        driver: req.driver._id,
        dateKey: todayKey,
      });
      if (!todayAttendance || todayAttendance.status !== ATTENDANCE_STATUS.PRESENT) {
        return next(
          new AppError(
            'Please mark your attendance (Check-In) for today before starting a trip.',
            403,
            'ATTENDANCE_REQUIRED'
          )
        );
      }
    }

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

    let parsedExpectedReturn = null;
    if (expectedReturnAt && String(expectedReturnAt).trim() !== '') {
      parsedExpectedReturn = new Date(expectedReturnAt);
      if (Number.isNaN(parsedExpectedReturn.getTime())) {
        return next(new AppError('Invalid expected return date/time.', 400, 'VALIDATION_ERROR'));
      }
    }

    let parsedExitTime = new Date();
    if (exitAt && String(exitAt).trim() !== '') {
      parsedExitTime = new Date(exitAt);
      if (Number.isNaN(parsedExitTime.getTime())) {
        return next(new AppError('Invalid departure date/time.', 400, 'VALIDATION_ERROR'));
      }
      if (isFutureBeyondSkew(parsedExitTime)) {
        return next(
          new AppError('Departure time cannot be in the future.', 400, 'FUTURE_TIMESTAMP')
        );
      }
    }

    const parsedExitKm = parseOptionalNumber(
      exitKm,
      'Odometer reading must be a valid non-negative number.'
    );
    if (
      parsedExitKm !== null &&
      typeof vehicle.lastKnownKm === 'number' &&
      parsedExitKm < vehicle.lastKnownKm &&
      req.driver.role !== 'admin'
    ) {
      return next(
        new AppError(
          `Exit odometer (${parsedExitKm} km) cannot be less than vehicle last known reading (${vehicle.lastKnownKm} km).`,
          400,
          'INVALID_ODOMETER'
        )
      );
    }
    const parsedStartFuel = parseOptionalNumber(
      startFuelLiters,
      'Starting fuel liters must be a valid non-negative number.'
    );
    const cleanedFuel = exitFuelReading ? String(exitFuelReading).trim() : null;

    uploadedPhoto = await uploadMeterPhoto(req.file.buffer, 'fleetreport/exit');

    const createdTrip = await Trip.create({
      driver: req.driver._id,
      vehicle: vehicle._id,
      destination: destinations.join(' -> ').slice(0, 500),
      destinations,
      expectedReturnAt: parsedExpectedReturn,
      exitAt: parsedExitTime,
      exitPhotoUrl: uploadedPhoto.url,
      exitPhotoPublicId: uploadedPhoto.publicId,
      exitPhotoUploadedAt: new Date(),
      exitKm: parsedExitKm,
      exitFuelReading: cleanedFuel,
      startFuelLiters: parsedStartFuel,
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

async function addDestination(req, res, next) {
  try {
    const newStop = String(req.body.destination || '').trim();
    if (!newStop) {
      return next(new AppError('Destination stop is required.', 400, 'VALIDATION_ERROR'));
    }

    const trip = await Trip.findById(req.params.id);
    if (!trip) {
      return next(new AppError('Trip not found.', 404, 'TRIP_NOT_FOUND'));
    }
    if (trip.driver.toString() !== req.driver._id.toString()) {
      return next(
        new AppError('You are not authorized to modify this trip.', 403, 'FORBIDDEN')
      );
    }
    if (trip.status !== TRIP_STATUS.OUT) {
      return next(
        new AppError('Cannot add destination to a completed trip.', 400, 'TRIP_COMPLETED')
      );
    }

    const currentStops =
      Array.isArray(trip.destinations) && trip.destinations.length > 0
        ? [...trip.destinations]
        : trip.destination
          ? [trip.destination]
          : [];

    if (currentStops.length >= 10) {
      return next(
        new AppError('Maximum 10 destinations allowed per trip.', 400, 'MAX_DESTINATIONS')
      );
    }

    currentStops.push(newStop);
    trip.destinations = currentStops;
    trip.destination = currentStops.join(' -> ').slice(0, 500);
    await trip.save();

    const populated = await Trip.findById(trip._id)
      .populate('driver', 'driverId name')
      .populate('vehicle', 'registrationNumber vehicleName');

    return res.status(200).json({
      success: true,
      data: {
        trip: serializeTrip(populated),
      },
    });
  } catch (err) {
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
  const uploadedPublicIds = [];
  try {
    const {
      entryKm,
      entryFuelReading,
      entryAt,
      endFuelLiters,
      manualAverage,
      extraLabels: rawExtraLabels,
    } = req.body;

    const activeTrip = await Trip.findOne({
      driver: req.driver._id,
      status: TRIP_STATUS.OUT,
    });

    if (!activeTrip) {
      return next(
        new AppError('No active trip found to complete.', 404, 'NO_ACTIVE_TRIP')
      );
    }

    const parsedEntryKm = parseOptionalNumber(
      entryKm,
      'Odometer reading must be a valid non-negative number.'
    );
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

    let parsedEntryTime = new Date();
    if (entryAt && String(entryAt).trim() !== '') {
      parsedEntryTime = new Date(entryAt);
      if (Number.isNaN(parsedEntryTime.getTime())) {
        return next(new AppError('Invalid arrival date/time.', 400, 'VALIDATION_ERROR'));
      }
      if (isFutureBeyondSkew(parsedEntryTime)) {
        return next(
          new AppError('Arrival time cannot be in the future.', 400, 'FUTURE_TIMESTAMP')
        );
      }
      if (parsedEntryTime <= activeTrip.exitAt) {
        return next(
          new AppError(
            'Arrival time must be after departure time.',
            400,
            'INVALID_TIME'
          )
        );
      }
    }

    const parsedEndFuel = parseOptionalNumber(
      endFuelLiters,
      'Ending fuel liters must be a valid non-negative number.'
    );
    const parsedManualAvg = parseOptionalNumber(
      manualAverage,
      'Manual average must be a valid non-negative number.'
    );

    const extraMeta = parseExtraMeta(req.body.extraMeta);
    const extraLabels = parseExtraLabels(rawExtraLabels);
    let totalRefuelLiters = 0;
    for (const meta of extraMeta) {
      if (typeof meta.refuelLiters === 'number' && Number.isFinite(meta.refuelLiters) && meta.refuelLiters >= 0) {
        totalRefuelLiters += meta.refuelLiters;
      }
    }

    if (
      activeTrip.startFuelLiters !== null &&
      parsedEndFuel !== null &&
      parsedEndFuel > activeTrip.startFuelLiters + totalRefuelLiters
    ) {
      return next(
        new AppError(
          'Ending fuel cannot exceed starting fuel plus refueled liters.',
          400,
          'INVALID_FUEL'
        )
      );
    }

    let suggestedAverage = null;
    if (
      activeTrip.startFuelLiters !== null &&
      parsedEndFuel !== null &&
      activeTrip.exitKm !== null &&
      parsedEntryKm !== null &&
      parsedEntryKm > activeTrip.exitKm
    ) {
      const fuelUsed = activeTrip.startFuelLiters + totalRefuelLiters - parsedEndFuel;
      const distance = parsedEntryKm - activeTrip.exitKm;
      if (fuelUsed > 0) {
        const avg = distance / fuelUsed;
        if (Number.isFinite(avg) && avg > 0) {
          suggestedAverage = Number(avg.toFixed(2));
        }
      }
    }

    const cleanedFuel = entryFuelReading ? String(entryFuelReading).trim() : null;
    const uploadedPhoto = await uploadMeterPhoto(req.file.buffer, 'fleetreport/entry');
    uploadedPublicIds.push(uploadedPhoto.publicId);

    const extraFiles = (req.files && req.files.extraPhotos) || [];
    const attachments = [];
    const nowUpload = new Date();
    for (let i = 0; i < extraFiles.length; i += 1) {
      const slipUpload = await uploadMeterPhoto(extraFiles[i].buffer, 'fleetreport/slips');
      uploadedPublicIds.push(slipUpload.publicId);
      const meta = extraMeta[i] || {};
      const label =
        (meta.label && meta.label.trim()) ||
        (extraLabels[i] && extraLabels[i].trim()) ||
        `Slip ${i + 1}`;
      attachments.push({
        label: label.slice(0, 80),
        photoUrl: slipUpload.url,
        cloudinaryPublicId: slipUpload.publicId,
        refuelLiters:
          typeof meta.refuelLiters === 'number' && Number.isFinite(meta.refuelLiters) && meta.refuelLiters >= 0
            ? meta.refuelLiters
            : null,
        amountRs:
          typeof meta.amountRs === 'number' && Number.isFinite(meta.amountRs) && meta.amountRs >= 0
            ? meta.amountRs
            : null,
        uploadedAt: nowUpload,
      });
    }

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
          entryAt: parsedEntryTime,
          entryPhotoUrl: uploadedPhoto.url,
          entryPhotoPublicId: uploadedPhoto.publicId,
          entryPhotoUploadedAt: nowUpload,
          entryKm: parsedEntryKm,
          entryFuelReading: cleanedFuel,
          endFuelLiters: parsedEndFuel,
          suggestedAverage,
          manualAverage: parsedManualAvg,
          attachments,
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
      for (const pubId of uploadedPublicIds) {
        await deleteMeterPhoto(pubId);
      }
      return next(
        new AppError('This trip has already been completed.', 409, 'DUPLICATE_ENTRY')
      );
    }

    if (parsedEntryKm !== null && typeof Vehicle.findByIdAndUpdate === 'function') {
      await Vehicle.findByIdAndUpdate(activeTrip.vehicle, {
        $set: { lastKnownKm: parsedEntryKm },
      });
    }

    return res.status(200).json({
      success: true,
      data: {
        trip: serializeTrip(updatedTrip),
      },
    });
  } catch (err) {
    for (const pubId of uploadedPublicIds) {
      await deleteMeterPhoto(pubId);
    }
    return next(err);
  }
}

async function getTripHistory(req, res, next) {
  try {
    const page = Math.max(1, Number(req.query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(req.query.limit) || 20));
    const filter = { driver: req.driver._id };

    const [trips, total] = await Promise.all([
      Trip.find(filter)
        .sort({ createdAt: -1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .populate('driver', 'driverId name')
        .populate('vehicle', 'registrationNumber vehicleName'),
      Trip.countDocuments(filter),
    ]);

    let totalDistanceKm = 0;
    let completedTrips = 0;
    for (const t of trips) {
      if (t.status === TRIP_STATUS.COMPLETED) {
        completedTrips += 1;
        if (typeof t.distanceKm === 'number') {
          totalDistanceKm += t.distanceKm;
        } else if (typeof t.entryKm === 'number' && typeof t.exitKm === 'number' && t.entryKm >= t.exitKm) {
          totalDistanceKm += t.entryKm - t.exitKm;
        }
      }
    }

    return res.status(200).json({
      success: true,
      data: {
        trips: trips.map(serializeTrip),
        summary: {
          totalTrips: total,
          completedTrips,
          totalDistanceKm: Number(totalDistanceKm.toFixed(1)),
        },
        pagination: {
          page,
          limit,
          total,
          totalPages: Math.ceil(total / limit),
        },
      },
    });
  } catch (err) {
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
  addDestination,
  getActiveTrip,
  getTripHistory,
  submitEntry,
  getTripById,
};
