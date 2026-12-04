const jwt = require('jsonwebtoken');
const Driver = require('../models/Driver');
const { DRIVER_STATUS } = require('../models/Driver');
const { config } = require('../config/env');
const AppError = require('../utils/AppError');

async function requireAuth(req, _res, next) {
  try {
    const authHeader = req.headers.authorization || '';
    if (!authHeader.startsWith('Bearer ')) {
      return next(new AppError('Authentication required', 401, 'UNAUTHORIZED'));
    }

    const token = authHeader.slice(7).trim();
    if (!token) {
      return next(new AppError('Authentication required', 401, 'UNAUTHORIZED'));
    }

    let payload;
    try {
      payload = jwt.verify(token, config.jwtSecret);
    } catch (err) {
      if (err.name === 'TokenExpiredError') {
        return next(new AppError('Session expired. Please log in again.', 401, 'TOKEN_EXPIRED'));
      }
      return next(new AppError('Invalid authentication token', 401, 'INVALID_TOKEN'));
    }

    const driver = await Driver.findById(payload.sub);
    if (!driver) {
      return next(new AppError('Driver account not found', 401, 'UNAUTHORIZED'));
    }

    if (driver.status === DRIVER_STATUS.PENDING) {
      return next(
        new AppError('Your account is waiting for admin approval.', 403, 'ACCOUNT_PENDING')
      );
    }
    if (driver.status === DRIVER_STATUS.REJECTED) {
      return next(
        new AppError('Your driver registration was rejected.', 403, 'ACCOUNT_REJECTED')
      );
    }
    if (driver.status === DRIVER_STATUS.SUSPENDED) {
      return next(
        new AppError('Your account has been suspended. Contact your fleet manager.', 403, 'ACCOUNT_SUSPENDED')
      );
    }

    if (!driver.active) {
      return next(
        new AppError('Driver account is inactive. Contact your fleet manager.', 403, 'DRIVER_INACTIVE')
      );
    }

    req.driver = driver;
    return next();
  } catch (err) {
    return next(err);
  }
}

function requireRole(...allowedRoles) {
  return (req, _res, next) => {
    if (!req.driver) {
      return next(new AppError('Authentication required', 401, 'UNAUTHORIZED'));
    }
    const role = req.driver.role || 'driver';
    if (!allowedRoles.includes(role)) {
      return next(
        new AppError('Access denied. Insufficient permissions.', 403, 'FORBIDDEN')
      );
    }
    return next();
  };
}

module.exports = { requireAuth, requireRole };
