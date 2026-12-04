const bcrypt = require('bcryptjs');
const Driver = require('../models/Driver');
const { DRIVER_STATUS } = require('../models/Driver');
const AuditLog = require('../models/AuditLog');
const AppError = require('../utils/AppError');

async function recordAudit(actorId, action, target, meta = {}) {
  try {
    await AuditLog.create({
      actor: actorId,
      action,
      target: String(target),
      meta,
    });
  } catch {
    // Audit logging should not crash primary flow if mocked in unit tests.
  }
}

async function listDrivers(req, res, next) {
  try {
    const { status, q } = req.query;
    const page = Math.max(1, Number(req.query.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(req.query.limit) || 25));

    const filter = {};
    if (status && Object.values(DRIVER_STATUS).includes(String(status).toUpperCase())) {
      filter.status = String(status).toUpperCase();
    }

    if (q && String(q).trim()) {
      const escaped = String(q).trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const regex = new RegExp(escaped, 'i');
      filter.$or = [{ driverId: regex }, { name: regex }, { phone: regex }];
    }

    const [drivers, total, pendingCount] = await Promise.all([
      Driver.find(filter)
        .sort({ createdAt: -1 })
        .skip((page - 1) * limit)
        .limit(limit),
      Driver.countDocuments(filter),
      Driver.countDocuments({ status: DRIVER_STATUS.PENDING }),
    ]);

    return res.status(200).json({
      success: true,
      data: {
        drivers: drivers.map((d) => d.toSafeJSON()),
        pendingCount,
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

async function approveDriver(req, res, next) {
  try {
    const driver = await Driver.findById(req.params.id);
    if (!driver) {
      return next(new AppError('Driver not found.', 404, 'DRIVER_NOT_FOUND'));
    }

    driver.status = DRIVER_STATUS.APPROVED;
    driver.active = true;
    driver.approvedBy = req.driver._id;
    driver.approvedAt = new Date();
    driver.rejectionReason = null;
    await driver.save();

    await recordAudit(req.driver._id, 'DRIVER_APPROVE', driver._id, {
      driverId: driver.driverId,
    });

    return res.status(200).json({
      success: true,
      data: { driver: driver.toSafeJSON() },
    });
  } catch (err) {
    return next(err);
  }
}

async function rejectDriver(req, res, next) {
  try {
    const reason = String(req.body.reason || '').trim();
    const driver = await Driver.findById(req.params.id);
    if (!driver) {
      return next(new AppError('Driver not found.', 404, 'DRIVER_NOT_FOUND'));
    }

    driver.status = DRIVER_STATUS.REJECTED;
    driver.rejectionReason = reason || 'Rejected by administrator.';
    await driver.save();

    await recordAudit(req.driver._id, 'DRIVER_REJECT', driver._id, {
      driverId: driver.driverId,
      reason: driver.rejectionReason,
    });

    return res.status(200).json({
      success: true,
      data: { driver: driver.toSafeJSON() },
    });
  } catch (err) {
    return next(err);
  }
}

async function suspendDriver(req, res, next) {
  try {
    const driver = await Driver.findById(req.params.id);
    if (!driver) {
      return next(new AppError('Driver not found.', 404, 'DRIVER_NOT_FOUND'));
    }
    if (driver._id.toString() === req.driver._id.toString()) {
      return next(new AppError('You cannot suspend your own account.', 400, 'SELF_SUSPEND'));
    }

    driver.status = DRIVER_STATUS.SUSPENDED;
    await driver.save();

    await recordAudit(req.driver._id, 'DRIVER_SUSPEND', driver._id, {
      driverId: driver.driverId,
    });

    return res.status(200).json({
      success: true,
      data: { driver: driver.toSafeJSON() },
    });
  } catch (err) {
    return next(err);
  }
}

async function reactivateDriver(req, res, next) {
  try {
    const driver = await Driver.findById(req.params.id);
    if (!driver) {
      return next(new AppError('Driver not found.', 404, 'DRIVER_NOT_FOUND'));
    }

    driver.status = DRIVER_STATUS.APPROVED;
    driver.active = true;
    driver.failedLoginAttempts = 0;
    driver.lockUntil = null;
    await driver.save();

    await recordAudit(req.driver._id, 'DRIVER_REACTIVATE', driver._id, {
      driverId: driver.driverId,
    });

    return res.status(200).json({
      success: true,
      data: { driver: driver.toSafeJSON() },
    });
  } catch (err) {
    return next(err);
  }
}

async function updateDriver(req, res, next) {
  try {
    const driver = await Driver.findById(req.params.id);
    if (!driver) {
      return next(new AppError('Driver not found.', 404, 'DRIVER_NOT_FOUND'));
    }

    const updates = {};
    if (req.body.name !== undefined) {
      driver.name = String(req.body.name).trim();
      updates.name = driver.name;
    }
    if (req.body.phone !== undefined) {
      driver.phone = req.body.phone ? String(req.body.phone).trim() : null;
      updates.phone = driver.phone;
    }
    if (req.body.active !== undefined) {
      driver.active = Boolean(req.body.active);
      updates.active = driver.active;
    }

    await driver.save();
    await recordAudit(req.driver._id, 'DRIVER_UPDATE', driver._id, updates);

    return res.status(200).json({
      success: true,
      data: { driver: driver.toSafeJSON() },
    });
  } catch (err) {
    return next(err);
  }
}

async function resetDriverPin(req, res, next) {
  try {
    const newPin = String(req.body.pin || '');
    const driver = await Driver.findById(req.params.id).select('+pinHash');
    if (!driver) {
      return next(new AppError('Driver not found.', 404, 'DRIVER_NOT_FOUND'));
    }

    driver.pinHash = await bcrypt.hash(newPin, 12);
    driver.failedLoginAttempts = 0;
    driver.lockUntil = null;
    await driver.save();

    await recordAudit(req.driver._id, 'DRIVER_RESET_PIN', driver._id, {
      driverId: driver.driverId,
    });

    return res.status(200).json({
      success: true,
      message: 'Driver PIN has been reset.',
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  recordAudit,
  listDrivers,
  approveDriver,
  rejectDriver,
  suspendDriver,
  reactivateDriver,
  updateDriver,
  resetDriverPin,
};
