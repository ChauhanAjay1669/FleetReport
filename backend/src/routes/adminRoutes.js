const express = require('express');
const { body, param } = require('express-validator');
const {
  listDrivers,
  approveDriver,
  rejectDriver,
  suspendDriver,
  reactivateDriver,
  updateDriver,
  resetDriverPin,
  getAdminAttendance,
  upsertAdminAttendance,
  getAdminAttendanceSummary,
} = require('../controllers/adminController');
const {
  getVehicleAvailability,
  getDriverAvailability,
  getAdminDashboard,
  updateAdminVehicle,
  listAdminTrips,
  exportAdminTripsCsv,
} = require('../controllers/adminFleetController');
const { requireAuth, requireRole } = require('../middleware/auth');
const { handleValidationErrors } = require('../middleware/validate');

const router = express.Router();

router.use(requireAuth, requireRole('admin'));

router.get('/drivers', listDrivers);

router.patch(
  '/drivers/:id/approve',
  [param('id').isMongoId().withMessage('Invalid driver ID.')],
  handleValidationErrors,
  approveDriver
);

router.patch(
  '/drivers/:id/reject',
  [
    param('id').isMongoId().withMessage('Invalid driver ID.'),
    body('reason')
      .optional({ values: 'falsy' })
      .trim()
      .isLength({ max: 300 })
      .withMessage('Reason must be at most 300 characters.'),
  ],
  handleValidationErrors,
  rejectDriver
);

router.patch(
  '/drivers/:id/suspend',
  [param('id').isMongoId().withMessage('Invalid driver ID.')],
  handleValidationErrors,
  suspendDriver
);

router.patch(
  '/drivers/:id/reactivate',
  [param('id').isMongoId().withMessage('Invalid driver ID.')],
  handleValidationErrors,
  reactivateDriver
);

router.patch(
  '/drivers/:id',
  [
    param('id').isMongoId().withMessage('Invalid driver ID.'),
    body('name')
      .optional()
      .trim()
      .isLength({ min: 2, max: 100 })
      .withMessage('Name must be between 2 and 100 characters.'),
    body('phone')
      .optional({ values: 'falsy' })
      .trim()
      .isLength({ max: 20 })
      .withMessage('Phone is too long.'),
    body('active')
      .optional()
      .isBoolean()
      .withMessage('Active must be a boolean.'),
  ],
  handleValidationErrors,
  updateDriver
);

router.post(
  '/drivers/:id/reset-pin',
  [
    param('id').isMongoId().withMessage('Invalid driver ID.'),
    body('pin')
      .notEmpty()
      .withMessage('PIN is required.')
      .isLength({ min: 4, max: 12 })
      .withMessage('PIN must be between 4 and 12 characters.'),
  ],
  handleValidationErrors,
  resetDriverPin
);

router.get('/attendance', getAdminAttendance);
router.put(
  '/attendance',
  [
    body('driverId').isMongoId().withMessage('Invalid driver ID.'),
    body('dateKey')
      .optional({ values: 'falsy' })
      .matches(/^\d{4}-\d{2}-\d{2}$/)
      .withMessage('dateKey must be YYYY-MM-DD.'),
    body('status')
      .isIn(['PRESENT', 'ABSENT', 'LEAVE', 'HALF_DAY'])
      .withMessage('Invalid attendance status.'),
    body('note')
      .optional({ values: 'falsy' })
      .trim()
      .isLength({ max: 300 })
      .withMessage('Note too long.'),
  ],
  handleValidationErrors,
  upsertAdminAttendance
);
router.get('/attendance/summary', getAdminAttendanceSummary);

router.get('/dashboard', getAdminDashboard);
router.get('/availability/vehicles', getVehicleAvailability);
router.get('/availability/drivers', getDriverAvailability);

router.patch(
  '/vehicles/:id',
  [
    param('id').isMongoId().withMessage('Invalid vehicle ID.'),
    body('vehicleName')
      .optional()
      .trim()
      .isLength({ min: 2, max: 100 })
      .withMessage('Vehicle name must be 2–100 characters.'),
    body('status')
      .optional()
      .isIn(['AVAILABLE', 'MAINTENANCE', 'INACTIVE'])
      .withMessage('Invalid vehicle status.'),
    body('active').optional().isBoolean().withMessage('Active must be boolean.'),
  ],
  handleValidationErrors,
  updateAdminVehicle
);

router.get('/trips', listAdminTrips);
router.get('/trips/export.csv', exportAdminTripsCsv);

module.exports = router;
