const express = require('express');
const rateLimit = require('express-rate-limit');
const { body } = require('express-validator');
const { loginDriver, getMe } = require('../controllers/authController');
const { requireAuth } = require('../middleware/auth');
const { handleValidationErrors } = require('../middleware/validate');

const router = express.Router();

const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    error: {
      code: 'RATE_LIMITED',
      message: 'Too many login attempts. Please try again later.',
    },
  },
});

router.post(
  '/driver-login',
  loginLimiter,
  [
    body('driverId')
      .trim()
      .notEmpty()
      .withMessage('Driver ID is required.')
      .isLength({ max: 32 })
      .withMessage('Driver ID is too long.'),
    body('pin')
      .notEmpty()
      .withMessage('PIN is required.')
      .isLength({ min: 4, max: 12 })
      .withMessage('PIN must be between 4 and 12 characters.'),
  ],
  handleValidationErrors,
  loginDriver
);

router.get('/me', requireAuth, getMe);

module.exports = router;
