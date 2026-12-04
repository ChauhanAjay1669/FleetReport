const Attendance = require('../models/Attendance');
const { ATTENDANCE_STATUS, MARKED_BY } = require('../models/Attendance');
const Trip = require('../models/Trip');
const { TRIP_STATUS } = require('../models/Trip');
const AppError = require('../utils/AppError');
const { getIstDateKey, getIstMonthPrefix } = require('../utils/istDate');

async function checkIn(req, res, next) {
  try {
    const dateKey = getIstDateKey();
    const existing = await Attendance.findOne({ driver: req.driver._id, dateKey });

    if (existing) {
      if (existing.status === ATTENDANCE_STATUS.PRESENT) {
        return res.status(200).json({
          success: true,
          alreadyCheckedIn: true,
          data: { attendance: existing },
        });
      }
      return next(
        new AppError(
          `Attendance for today is already marked as ${existing.status}.`,
          409,
          'ATTENDANCE_ALREADY_MARKED'
        )
      );
    }

    const lat = req.body?.lat !== undefined ? Number(req.body.lat) : null;
    const lng = req.body?.lng !== undefined ? Number(req.body.lng) : null;

    const record = await Attendance.create({
      driver: req.driver._id,
      dateKey,
      status: ATTENDANCE_STATUS.PRESENT,
      checkInAt: new Date(),
      markedBy: MARKED_BY.SELF,
      checkInLocation:
        Number.isFinite(lat) && Number.isFinite(lng) ? { lat, lng } : undefined,
    });

    return res.status(201).json({
      success: true,
      data: { attendance: record },
    });
  } catch (err) {
    if (err.code === 11000) {
      const existing = await Attendance.findOne({
        driver: req.driver._id,
        dateKey: getIstDateKey(),
      });
      return res.status(200).json({
        success: true,
        alreadyCheckedIn: true,
        data: { attendance: existing },
      });
    }
    return next(err);
  }
}

async function checkOut(req, res, next) {
  try {
    const dateKey = getIstDateKey();
    const existing = await Attendance.findOne({ driver: req.driver._id, dateKey });
    if (!existing || existing.status !== ATTENDANCE_STATUS.PRESENT) {
      return next(
        new AppError('You must check in before checking out.', 400, 'NOT_CHECKED_IN')
      );
    }
    if (existing.checkOutAt) {
      return res.status(200).json({
        success: true,
        alreadyCheckedOut: true,
        data: { attendance: existing },
      });
    }

    const activeTrip = await Trip.findOne({
      driver: req.driver._id,
      status: TRIP_STATUS.OUT,
    });
    if (activeTrip) {
      return next(
        new AppError(
          'Cannot check out while an active trip is in progress. Submit Vehicle Entry first.',
          409,
          'ACTIVE_TRIP_EXISTS'
        )
      );
    }

    existing.checkOutAt = new Date();
    await existing.save();

    return res.status(200).json({
      success: true,
      data: { attendance: existing },
    });
  } catch (err) {
    return next(err);
  }
}

async function getTodayAttendance(req, res, next) {
  try {
    const dateKey = getIstDateKey();
    const record = await Attendance.findOne({ driver: req.driver._id, dateKey });

    return res.status(200).json({
      success: true,
      data: {
        dateKey,
        attendance: record || null,
      },
    });
  } catch (err) {
    return next(err);
  }
}

async function getMyAttendance(req, res, next) {
  try {
    const month = getIstMonthPrefix(req.query.month);
    const records = await Attendance.find({
      driver: req.driver._id,
      dateKey: { $regex: `^${month}-` },
    }).sort({ dateKey: 1 });

    const summary = { PRESENT: 0, ABSENT: 0, LEAVE: 0, HALF_DAY: 0 };
    for (const r of records) {
      if (summary[r.status] !== undefined) {
        summary[r.status] += 1;
      }
    }

    return res.status(200).json({
      success: true,
      data: {
        month,
        records,
        summary,
      },
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  checkIn,
  checkOut,
  getTodayAttendance,
  getMyAttendance,
};
