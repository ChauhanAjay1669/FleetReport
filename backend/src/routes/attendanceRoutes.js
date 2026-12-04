const express = require('express');
const {
  checkIn,
  checkOut,
  getTodayAttendance,
  getMyAttendance,
} = require('../controllers/attendanceController');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

router.use(requireAuth);

router.post('/check-in', checkIn);
router.post('/check-out', checkOut);
router.get('/today', getTodayAttendance);
router.get('/my', getMyAttendance);

module.exports = router;
