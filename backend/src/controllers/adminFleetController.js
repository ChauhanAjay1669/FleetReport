const Driver = require('../models/Driver');
const { DRIVER_ROLES, DRIVER_STATUS } = require('../models/Driver');
const Vehicle = require('../models/Vehicle');
const { VEHICLE_STATUS } = require('../models/Vehicle');
const Trip = require('../models/Trip');
const { TRIP_STATUS } = require('../models/Trip');
const { config } = require('../config/env');
const { getIstDateKey } = require('../utils/istDate');
const { serializeTrip } = require('../utils/tripSerializer');
const AppError = require('../utils/AppError');
const { recordAudit } = require('./adminController');

const THIRTY_DAYS_MS = 30 * 24 * 60 * 60 * 1000;

function computeExpiryWarnings(v, now = new Date()) {
  const cutoff = new Date(now.getTime() + THIRTY_DAYS_MS);
  const warnings = [];
  const checks = [
    ['insuranceExpiry', 'Insurance'],
    ['pucExpiry', 'PUC'],
    ['fitnessExpiry', 'Fitness'],
  ];
  for (const [field, label] of checks) {
    if (v[field]) {
      const dt = new Date(v[field]);
      if (dt <= now) {
        warnings.push(`${label} expired`);
      } else if (dt <= cutoff) {
        warnings.push(`${label} expiring soon`);
      }
    }
  }
  if (
    typeof v.serviceDueKm === 'number' &&
    typeof v.lastKnownKm === 'number' &&
    v.lastKnownKm >= v.serviceDueKm
  ) {
    warnings.push('Service due');
  }
  return warnings;
}

async function computeVehiclesAvailability(statusFilter, queryText) {
  const match = {};
  if (queryText && String(queryText).trim()) {
    const escaped = String(queryText).trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(escaped, 'i');
    match.$or = [{ registrationNumber: regex }, { vehicleName: regex }];
  }

  const rows = await Vehicle.aggregate([
    { $match: match },
    {
      $lookup: {
        from: 'trips',
        let: { vehId: '$_id' },
        pipeline: [
          {
            $match: {
              $expr: {
                $and: [
                  { $eq: ['$vehicle', '$$vehId'] },
                  { $eq: ['$status', TRIP_STATUS.OUT] },
                ],
              },
            },
          },
          {
            $lookup: {
              from: 'drivers',
              localField: 'driver',
              foreignField: '_id',
              as: 'driverDoc',
            },
          },
          { $unwind: { path: '$driverDoc', preserveNullAndEmptyArrays: true } },
        ],
        as: 'activeTrips',
      },
    },
    { $sort: { registrationNumber: 1 } },
  ]);

  const now = new Date();
  const mapped = rows.map((v) => {
    const activeTrip = v.activeTrips && v.activeTrips[0];
    let liveStatus;
    if (activeTrip) {
      liveStatus = 'ON_TRIP';
    } else if (!v.active || v.status === VEHICLE_STATUS.INACTIVE) {
      liveStatus = VEHICLE_STATUS.INACTIVE;
    } else if (v.status === VEHICLE_STATUS.MAINTENANCE) {
      liveStatus = VEHICLE_STATUS.MAINTENANCE;
    } else {
      liveStatus = VEHICLE_STATUS.AVAILABLE;
    }

    return {
      id: v._id.toString(),
      registrationNumber: v.registrationNumber,
      vehicleName: v.vehicleName,
      storedStatus: v.status || VEHICLE_STATUS.AVAILABLE,
      liveStatus,
      active: Boolean(v.active),
      lastKnownKm: v.lastKnownKm ?? null,
      insuranceExpiry: v.insuranceExpiry ?? null,
      pucExpiry: v.pucExpiry ?? null,
      fitnessExpiry: v.fitnessExpiry ?? null,
      serviceDueKm: v.serviceDueKm ?? null,
      expiryWarnings: computeExpiryWarnings(v, now),
      currentTrip: activeTrip
        ? {
            tripId: activeTrip._id.toString(),
            driverName: activeTrip.driverDoc?.name || null,
            driverCode: activeTrip.driverDoc?.driverId || null,
            destination: activeTrip.destination,
            exitAt: activeTrip.exitAt,
          }
        : null,
    };
  });

  if (statusFilter && String(statusFilter).trim()) {
    const target = String(statusFilter).trim().toUpperCase();
    return mapped.filter((m) => m.liveStatus === target);
  }
  return mapped;
}

async function computeDriversAvailability(statusFilter, queryText) {
  const todayKey = getIstDateKey();
  const match = { role: DRIVER_ROLES.DRIVER };
  if (queryText && String(queryText).trim()) {
    const escaped = String(queryText).trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(escaped, 'i');
    match.$or = [{ driverId: regex }, { name: regex }, { phone: regex }];
  }

  const rows = await Driver.aggregate([
    { $match: match },
    {
      $lookup: {
        from: 'trips',
        let: { drvId: '$_id' },
        pipeline: [
          {
            $match: {
              $expr: {
                $and: [
                  { $eq: ['$driver', '$$drvId'] },
                  { $eq: ['$status', TRIP_STATUS.OUT] },
                ],
              },
            },
          },
          {
            $lookup: {
              from: 'vehicles',
              localField: 'vehicle',
              foreignField: '_id',
              as: 'vehicleDoc',
            },
          },
          { $unwind: { path: '$vehicleDoc', preserveNullAndEmptyArrays: true } },
        ],
        as: 'activeTrips',
      },
    },
    {
      $lookup: {
        from: 'attendances',
        let: { drvId: '$_id' },
        pipeline: [
          {
            $match: {
              $expr: {
                $and: [
                  { $eq: ['$driver', '$$drvId'] },
                  { $eq: ['$dateKey', todayKey] },
                ],
              },
            },
          },
        ],
        as: 'todayAttendance',
      },
    },
    { $sort: { name: 1 } },
  ]);

  const mapped = rows.map((d) => {
    const activeTrip = d.activeTrips && d.activeTrips[0];
    const att = d.todayAttendance && d.todayAttendance[0];

    let liveStatus;
    if (d.status !== DRIVER_STATUS.APPROVED || !d.active) {
      liveStatus = 'UNAVAILABLE';
    } else if (activeTrip) {
      liveStatus = 'ON_TRIP';
    } else if (!att) {
      liveStatus = 'NOT_CHECKED_IN';
    } else if (att.status === 'LEAVE') {
      liveStatus = 'ON_LEAVE';
    } else if (att.status === 'ABSENT') {
      liveStatus = 'ABSENT';
    } else if (att.status === 'PRESENT' && !att.checkOutAt) {
      liveStatus = 'AVAILABLE';
    } else if (att.status === 'HALF_DAY') {
      liveStatus = 'HALF_DAY';
    } else {
      liveStatus = 'CHECKED_OUT';
    }

    return {
      id: d._id.toString(),
      driverId: d.driverId,
      name: d.name,
      phone: d.phone ?? null,
      accountStatus: d.status,
      liveStatus,
      checkInAt: att?.checkInAt ?? null,
      checkOutAt: att?.checkOutAt ?? null,
      currentTrip: activeTrip
        ? {
            tripId: activeTrip._id.toString(),
            vehicleRegistration: activeTrip.vehicleDoc?.registrationNumber || null,
            vehicleName: activeTrip.vehicleDoc?.vehicleName || null,
            destination: activeTrip.destination,
            exitAt: activeTrip.exitAt,
          }
        : null,
    };
  });

  if (statusFilter && String(statusFilter).trim()) {
    const target = String(statusFilter).trim().toUpperCase();
    return mapped.filter((m) => m.liveStatus === target);
  }
  return mapped;
}

async function getVehicleAvailability(req, res, next) {
  try {
    const vehicles = await computeVehiclesAvailability(req.query.status, req.query.q);
    return res.status(200).json({
      success: true,
      data: { vehicles },
    });
  } catch (err) {
    return next(err);
  }
}

async function getDriverAvailability(req, res, next) {
  try {
    const drivers = await computeDriversAvailability(req.query.status, req.query.q);
    return res.status(200).json({
      success: true,
      data: { drivers },
    });
  } catch (err) {
    return next(err);
  }
}

async function getAdminDashboard(_req, res, next) {
  try {
    const overdueCutoff = new Date(
      Date.now() - config.overdueTripHours * 60 * 60 * 1000
    );

    const [vehicles, drivers, overdueTripsCount, pendingApprovals] =
      await Promise.all([
        computeVehiclesAvailability(),
        computeDriversAvailability(),
        Trip.countDocuments({
          status: TRIP_STATUS.OUT,
          exitAt: { $lte: overdueCutoff },
        }),
        Driver.countDocuments({ status: DRIVER_STATUS.PENDING }),
      ]);

    const vehicleCounts = {
      total: vehicles.length,
      available: vehicles.filter((v) => v.liveStatus === 'AVAILABLE').length,
      onTrip: vehicles.filter((v) => v.liveStatus === 'ON_TRIP').length,
      maintenance: vehicles.filter((v) => v.liveStatus === 'MAINTENANCE').length,
      inactive: vehicles.filter((v) => v.liveStatus === 'INACTIVE').length,
    };

    const driverCounts = {
      total: drivers.length,
      available: drivers.filter((d) => d.liveStatus === 'AVAILABLE').length,
      onTrip: drivers.filter((d) => d.liveStatus === 'ON_TRIP').length,
      absent: drivers.filter((d) => d.liveStatus === 'ABSENT').length,
      notCheckedIn: drivers.filter((d) => d.liveStatus === 'NOT_CHECKED_IN').length,
      onLeave: drivers.filter((d) => d.liveStatus === 'ON_LEAVE').length,
    };

    const expiringDocuments = vehicles.filter(
      (v) => v.expiryWarnings && v.expiryWarnings.length > 0
    ).length;

    return res.status(200).json({
      success: true,
      data: {
        vehicles: vehicleCounts,
        drivers: driverCounts,
        overdueTrips: overdueTripsCount,
        pendingApprovals,
        expiringDocuments,
      },
    });
  } catch (err) {
    return next(err);
  }
}

async function updateAdminVehicle(req, res, next) {
  try {
    const vehicle = await Vehicle.findById(req.params.id);
    if (!vehicle) {
      return next(new AppError('Vehicle not found.', 404, 'VEHICLE_NOT_FOUND'));
    }

    const updates = {};
    if (req.body.vehicleName !== undefined) {
      vehicle.vehicleName = String(req.body.vehicleName).trim();
      updates.vehicleName = vehicle.vehicleName;
    }
    if (req.body.status !== undefined) {
      vehicle.status = req.body.status;
      updates.status = vehicle.status;
    }
    if (req.body.active !== undefined) {
      vehicle.active = Boolean(req.body.active);
      updates.active = vehicle.active;
    }
    if (req.body.serviceDueKm !== undefined) {
      vehicle.serviceDueKm =
        req.body.serviceDueKm === null ? null : Number(req.body.serviceDueKm);
      updates.serviceDueKm = vehicle.serviceDueKm;
    }
    for (const dateField of ['insuranceExpiry', 'pucExpiry', 'fitnessExpiry']) {
      if (req.body[dateField] !== undefined) {
        vehicle[dateField] = req.body[dateField]
          ? new Date(req.body[dateField])
          : null;
        updates[dateField] = vehicle[dateField];
      }
    }

    await vehicle.save();
    await recordAudit(req.driver._id, 'VEHICLE_UPDATE', vehicle._id, updates);

    return res.status(200).json({
      success: true,
      data: { vehicle: vehicle.toSafeJSON() },
    });
  } catch (err) {
    return next(err);
  }
}

function buildAdminTripFilter(query) {
  const filter = {};
  if (query.status && Object.values(TRIP_STATUS).includes(String(query.status).toUpperCase())) {
    filter.status = String(query.status).toUpperCase();
  }
  if (query.driverId) {
    filter.driver = query.driverId;
  }
  if (query.vehicleId) {
    filter.vehicle = query.vehicleId;
  }
  if (query.from || query.to) {
    filter.exitAt = {};
    if (query.from) filter.exitAt.$gte = new Date(query.from);
    if (query.to) {
      const toDate = new Date(query.to);
      toDate.setHours(23, 59, 59, 999);
      filter.exitAt.$lte = toDate;
    }
  }
  return filter;
}

async function listAdminTrips(req, res, next) {
  try {
    const filter = buildAdminTripFilter(req.query);
    const page = Math.max(1, Number(req.query.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(req.query.limit) || 25));

    const [trips, total] = await Promise.all([
      Trip.find(filter)
        .sort({ exitAt: -1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .populate('driver', 'driverId name')
        .populate('vehicle', 'registrationNumber vehicleName'),
      Trip.countDocuments(filter),
    ]);

    return res.status(200).json({
      success: true,
      data: {
        trips: trips.map(serializeTrip),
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

function csvCell(val) {
  const str = val === null || val === undefined ? '' : String(val);
  if (/[",\n\r]/.test(str)) {
    return `"${str.replace(/"/g, '""')}"`;
  }
  return str;
}

async function exportAdminTripsCsv(req, res, next) {
  try {
    const filter = buildAdminTripFilter(req.query);
    const trips = await Trip.find(filter)
      .sort({ exitAt: -1 })
      .limit(1000)
      .populate('driver', 'driverId name')
      .populate('vehicle', 'registrationNumber vehicleName');

    const header = [
      'Trip ID',
      'Status',
      'Driver ID',
      'Driver Name',
      'Vehicle No',
      'Vehicle Model',
      'Route',
      'Exit Time',
      'Entry Time',
      'Start KM',
      'End KM',
      'Start Fuel (L)',
      'End Fuel (L)',
      'Suggested Avg',
      'Reported Avg',
    ].join(',');

    const lines = trips.map((t) => {
      const s = serializeTrip(t);
      return [
        s.id,
        s.status,
        s.driver.driverId || '',
        s.driver.name || '',
        s.vehicle.registrationNumber || '',
        s.vehicle.vehicleName || '',
        s.destinations.join(' -> '),
        s.exitAt ? new Date(s.exitAt).toISOString() : '',
        s.entryAt ? new Date(s.entryAt).toISOString() : '',
        s.exitKm ?? '',
        s.entryKm ?? '',
        s.startFuelLiters ?? '',
        s.endFuelLiters ?? '',
        s.suggestedAverage ?? '',
        s.manualAverage ?? '',
      ]
        .map(csvCell)
        .join(',');
    });

    const csv = [header, ...lines].join('\n');
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', 'attachment; filename="fleetreport-trips.csv"');
    return res.status(200).send(csv);
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  getVehicleAvailability,
  getDriverAvailability,
  getAdminDashboard,
  updateAdminVehicle,
  listAdminTrips,
  exportAdminTripsCsv,
};
