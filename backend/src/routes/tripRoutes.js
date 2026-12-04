const express = require('express');
const { body, param } = require('express-validator');
const {
  submitExit,
  getActiveTrip,
  submitEntry,
  getTripById,
} = require('../controllers/tripController');
const { requireAuth } = require('../middleware/auth');
const { uploadSinglePhoto, validateUploadedImage } = require('../middleware/upload');
const { handleValidationErrors } = require('../middleware/validate');

const router = express.Router();

router.post(
  '/exit',
  requireAuth,
  uploadSinglePhoto,
  validateUploadedImage,
  [
    body('vehicleId')
      .trim()
      .notEmpty()
      .withMessage('Vehicle selection is required.')
      .isMongoId()
      .withMessage('Invalid vehicle identifier.'),
    body('destination')
      .trim()
      .notEmpty()
      .withMessage('Destination is required.')
      .isLength({ max: 200 })
      .withMessage('Destination must be at most 200 characters.'),
    body('expectedReturnAt')
      .notEmpty()
      .withMessage('Expected return date and time are required.')
      .isISO8601()
      .withMessage('Expected return date/time must be a valid ISO-8601 timestamp.'),
    body('exitKm')
      .optional({ values: 'falsy' })
      .isFloat({ min: 0 })
      .withMessage('Exit odometer reading must be a non-negative number.'),
    body('exitFuelReading')
      .optional({ values: 'falsy' })
      .trim()
      .isLength({ max: 40 })
      .withMessage('Fuel reading is too long.'),
  ],
  handleValidationErrors,
  submitExit
);

router.get('/active', requireAuth, getActiveTrip);

router.post(
  '/entry',
  requireAuth,
  uploadSinglePhoto,
  validateUploadedImage,
  [
    body('entryKm')
      .optional({ values: 'falsy' })
      .isFloat({ min: 0 })
      .withMessage('Entry odometer reading must be a non-negative number.'),
    body('entryFuelReading')
      .optional({ values: 'falsy' })
      .trim()
      .isLength({ max: 40 })
      .withMessage('Fuel reading is too long.'),
  ],
  handleValidationErrors,
  submitEntry
);

router.get(
  '/:id',
  requireAuth,
  [param('id').isMongoId().withMessage('Invalid trip identifier.')],
  handleValidationErrors,
  getTripById
);

module.exports = router;
