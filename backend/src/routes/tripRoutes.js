const express = require('express');
const { body, param } = require('express-validator');
const {
  submitExit,
  addDestination,
  getActiveTrip,
  getTripHistory,
  submitEntry,
  getTripById,
} = require('../controllers/tripController');
const { requireAuth } = require('../middleware/auth');
const {
  uploadSinglePhoto,
  uploadEntryPhotos,
  validateUploadedImage,
  validateEntryImages,
} = require('../middleware/upload');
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
      .optional({ values: 'falsy' })
      .trim()
      .isLength({ max: 200 })
      .withMessage('Destination must be at most 200 characters.'),
    body('expectedReturnAt')
      .optional({ values: 'falsy' })
      .isISO8601()
      .withMessage('Expected return date/time must be a valid ISO-8601 timestamp.'),
    body('exitAt')
      .optional({ values: 'falsy' })
      .isISO8601()
      .withMessage('Departure date/time must be a valid ISO-8601 timestamp.'),
    body('exitKm')
      .optional({ values: 'falsy' })
      .isFloat({ min: 0 })
      .withMessage('Exit odometer reading must be a non-negative number.'),
    body('exitFuelReading')
      .optional({ values: 'falsy' })
      .trim()
      .isLength({ max: 40 })
      .withMessage('Fuel reading is too long.'),
    body('startFuelLiters')
      .optional({ values: 'falsy' })
      .isFloat({ min: 0 })
      .withMessage('Starting fuel liters must be a non-negative number.'),
  ],
  handleValidationErrors,
  submitExit
);

router.get('/active', requireAuth, getActiveTrip);
router.get('/history', requireAuth, getTripHistory);

router.post(
  '/:id/destinations',
  requireAuth,
  [
    param('id').isMongoId().withMessage('Invalid trip identifier.'),
    body('destination')
      .trim()
      .notEmpty()
      .withMessage('Destination stop is required.')
      .isLength({ max: 100 })
      .withMessage('Destination stop must be at most 100 characters.'),
  ],
  handleValidationErrors,
  addDestination
);

router.post(
  '/entry',
  requireAuth,
  uploadEntryPhotos,
  validateEntryImages,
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
    body('entryAt')
      .optional({ values: 'falsy' })
      .isISO8601()
      .withMessage('Arrival date/time must be a valid ISO-8601 timestamp.'),
    body('endFuelLiters')
      .optional({ values: 'falsy' })
      .isFloat({ min: 0 })
      .withMessage('Ending fuel liters must be a non-negative number.'),
    body('manualAverage')
      .optional({ values: 'falsy' })
      .isFloat({ min: 0 })
      .withMessage('Manual average must be a non-negative number.'),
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
