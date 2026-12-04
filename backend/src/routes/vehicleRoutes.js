const express = require('express');
const { body } = require('express-validator');
const { getAvailableVehicles, createVehicle } = require('../controllers/vehicleController');
const { requireAuth } = require('../middleware/auth');
const { handleValidationErrors } = require('../middleware/validate');

const router = express.Router();

router.get('/available', requireAuth, getAvailableVehicles);

router.post(
  '/',
  requireAuth,
  [
    body('registrationNumber')
      .trim()
      .notEmpty()
      .withMessage('Vehicle registration number is required.')
      .isLength({ min: 4, max: 24 })
      .withMessage('Vehicle number must be between 4 and 24 characters.'),
    body('vehicleName')
      .trim()
      .notEmpty()
      .withMessage('Vehicle model name is required.')
      .isLength({ min: 2, max: 80 })
      .withMessage('Vehicle model name must be between 2 and 80 characters.'),
  ],
  handleValidationErrors,
  createVehicle
);

module.exports = router;
