const { validationResult } = require('express-validator');
const AppError = require('../utils/AppError');

function handleValidationErrors(req, _res, next) {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    const first = errors.array()[0];
    return next(new AppError(first.msg || 'Invalid request input', 400, 'VALIDATION_ERROR'));
  }
  return next();
}

module.exports = { handleValidationErrors };
