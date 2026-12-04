const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const Driver = require('../models/Driver');
const { DRIVER_ROLES, DRIVER_STATUS } = require('../models/Driver');
const { config } = require('../config/env');
const AppError = require('../utils/AppError');

const MAX_FAILED_ATTEMPTS = 5;
const LOCK_DURATION_MS = 15 * 60 * 1000;

async function loginDriver(req, res, next) {
  try {
    const driverId = String(req.body.driverId || '').trim().toUpperCase();
    const pin = String(req.body.pin || '');

    const driver = await Driver.findOne({ driverId }).select('+pinHash');
    if (!driver) {
      return next(new AppError('Invalid Driver ID or PIN.', 401, 'INVALID_CREDENTIALS'));
    }

    if (driver.lockUntil && new Date(driver.lockUntil) > new Date()) {
      const minsLeft = Math.ceil((new Date(driver.lockUntil).getTime() - Date.now()) / 60000);
      return next(
        new AppError(
          `Account locked due to multiple failed PIN attempts. Try again in ${minsLeft} minute(s).`,
          423,
          'ACCOUNT_LOCKED'
        )
      );
    }

    const isPinValid = await bcrypt.compare(pin, driver.pinHash);
    if (!isPinValid) {
      const nextAttempts = (driver.failedLoginAttempts || 0) + 1;
      driver.failedLoginAttempts = nextAttempts;
      if (nextAttempts >= MAX_FAILED_ATTEMPTS) {
        driver.lockUntil = new Date(Date.now() + LOCK_DURATION_MS);
      }
      if (typeof driver.save === 'function') {
        await driver.save();
      }
      return next(new AppError('Invalid Driver ID or PIN.', 401, 'INVALID_CREDENTIALS'));
    }

    if (driver.status === DRIVER_STATUS.PENDING) {
      return next(
        new AppError(
          'Your account is waiting for admin approval.',
          403,
          'ACCOUNT_PENDING'
        )
      );
    }

    if (driver.status === DRIVER_STATUS.REJECTED) {
      const reason = driver.rejectionReason
        ? ` Reason: ${driver.rejectionReason}`
        : '';
      return next(
        new AppError(
          `Your driver registration was rejected.${reason}`,
          403,
          'ACCOUNT_REJECTED'
        )
      );
    }

    if (driver.status === DRIVER_STATUS.SUSPENDED) {
      return next(
        new AppError(
          'Your account has been suspended. Contact your fleet manager.',
          403,
          'ACCOUNT_SUSPENDED'
        )
      );
    }

    if (!driver.active) {
      return next(
        new AppError('Driver account is inactive. Contact your fleet manager.', 403, 'DRIVER_INACTIVE')
      );
    }

    driver.failedLoginAttempts = 0;
    driver.lockUntil = null;
    driver.lastLoginAt = new Date();
    if (typeof driver.save === 'function') {
      await driver.save();
    }

    const role = driver.role || DRIVER_ROLES.DRIVER;
    const token = jwt.sign(
      {
        sub: driver._id.toString(),
        driverId: driver.driverId,
        role,
      },
      config.jwtSecret,
      { expiresIn: config.jwtExpiresIn }
    );

    return res.status(200).json({
      success: true,
      data: {
        token,
        expiresIn: config.jwtExpiresIn,
        driver: driver.toSafeJSON(),
      },
    });
  } catch (err) {
    return next(err);
  }
}

async function signupDriver(req, res, next) {
  try {
    const driverId = String(req.body.driverId || '').trim().toUpperCase();
    const name = String(req.body.name || '').trim();
    const phone = req.body.phone ? String(req.body.phone).trim() : null;
    const pin = String(req.body.pin || '');

    const existing = await Driver.findOne({ driverId });
    if (existing) {
      return next(
        new AppError('Driver ID already registered. Please sign in.', 409, 'DRIVER_EXISTS')
      );
    }

    const pinHash = await bcrypt.hash(pin, 12);
    const driver = await Driver.create({
      driverId,
      name,
      phone,
      pinHash,
      role: DRIVER_ROLES.DRIVER,
      status: DRIVER_STATUS.PENDING,
      active: true,
    });

    return res.status(201).json({
      success: true,
      message: 'Your account is waiting for admin approval',
      data: {
        driver: driver.toSafeJSON(),
      },
    });
  } catch (err) {
    return next(err);
  }
}

async function getMe(req, res) {
  return res.status(200).json({
    success: true,
    data: {
      driver: req.driver.toSafeJSON(),
    },
  });
}

module.exports = { loginDriver, signupDriver, getMe };
