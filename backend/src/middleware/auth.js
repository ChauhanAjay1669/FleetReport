const jwt = require('jsonwebtoken');
const Driver = require('../models/Driver');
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

module.exports = { requireAuth };
