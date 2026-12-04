const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const Driver = require('../models/Driver');
const { config } = require('../config/env');
const AppError = require('../utils/AppError');

async function loginDriver(req, res, next) {
  try {
    const driverId = String(req.body.driverId || '').trim().toUpperCase();
    const pin = String(req.body.pin || '');

    const driver = await Driver.findOne({ driverId }).select('+pinHash');
    if (!driver) {
      return next(new AppError('Invalid Driver ID or PIN.', 401, 'INVALID_CREDENTIALS'));
    }

    if (!driver.active) {
      return next(
        new AppError('Driver account is inactive. Contact your fleet manager.', 403, 'DRIVER_INACTIVE')
      );
    }

    const isPinValid = await bcrypt.compare(pin, driver.pinHash);
    if (!isPinValid) {
      return next(new AppError('Invalid Driver ID or PIN.', 401, 'INVALID_CREDENTIALS'));
    }

    const token = jwt.sign(
      {
        sub: driver._id.toString(),
        driverId: driver.driverId,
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
      pinHash,
      active: true,
    });

    const token = jwt.sign(
      {
        sub: driver._id.toString(),
        driverId: driver.driverId,
      },
      config.jwtSecret,
      { expiresIn: config.jwtExpiresIn }
    );

    return res.status(201).json({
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

async function getMe(req, res) {
  return res.status(200).json({
    success: true,
    data: {
      driver: req.driver.toSafeJSON(),
    },
  });
}

module.exports = { loginDriver, signupDriver, getMe };
