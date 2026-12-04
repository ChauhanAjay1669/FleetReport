const express = require('express');
const { getAvailableVehicles } = require('../controllers/vehicleController');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

router.get('/available', requireAuth, getAvailableVehicles);

module.exports = router;
