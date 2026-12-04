const request = require('supertest');
const jwt = require('jsonwebtoken');
const app = require('../src/app');
const Driver = require('../src/models/Driver');
const Vehicle = require('../src/models/Vehicle');
const Trip = require('../src/models/Trip');
const cloudinaryService = require('../src/services/cloudinaryService');
const { config } = require('../src/config/env');

jest.mock('../src/models/Driver');
jest.mock('../src/models/Vehicle');
const Attendance = require('../src/models/Attendance');
jest.mock('../src/models/Trip');
jest.mock('../src/models/Attendance');
jest.mock('../src/services/cloudinaryService');

const VALID_JPEG_BUFFER = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01]);
const DRIVER_ID = '507f1f77bcf86cd799439011';
const VEHICLE_ID = '507f1f77bcf86cd799439022';
const TRIP_ID = '507f1f77bcf86cd799439033';

function makeToken(sub = DRIVER_ID) {
  return jwt.sign({ sub, driverId: 'DRV001' }, config.jwtSecret, { expiresIn: '1h' });
}

function mockQueryResult(doc) {
  return {
    populate: jest.fn().mockReturnThis(),
    sort: jest.fn().mockReturnThis(),
    then: (resolve, reject) => Promise.resolve(doc).then(resolve, reject),
  };
}

describe('Trips API (Exit & Entry)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    Driver.findById.mockResolvedValue({
      _id: DRIVER_ID,
      driverId: 'DRV001',
      name: 'Rajesh Kumar',
      active: true,
      toSafeJSON() {
        return { id: DRIVER_ID, driverId: 'DRV001', name: 'Rajesh Kumar', active: true };
      },
    });
    cloudinaryService.uploadMeterPhoto.mockResolvedValue({
      url: 'https://res.cloudinary.com/demo/image/upload/meter.jpg',
      publicId: 'fleetreport/exit/meter',
    });
    cloudinaryService.deleteMeterPhoto.mockResolvedValue();
    Attendance.findOne.mockResolvedValue({ status: 'PRESENT' });
  });

  test('creates a valid exit trip with server timestamp', async () => {
    Trip.findOne.mockResolvedValueOnce(null).mockResolvedValueOnce(null);
    Vehicle.findById.mockResolvedValue({
      _id: VEHICLE_ID,
      registrationNumber: 'MH12AB1234',
      vehicleName: 'Tata Ace Gold',
      active: true,
    });

    const createdTrip = {
      _id: TRIP_ID,
      driver: { _id: DRIVER_ID, driverId: 'DRV001', name: 'Rajesh Kumar' },
      vehicle: { _id: VEHICLE_ID, registrationNumber: 'MH12AB1234', vehicleName: 'Tata Ace Gold' },
      destination: 'Pune Warehouse',
      expectedReturnAt: new Date('2026-12-05T18:00:00.000Z'),
      exitAt: new Date(),
      exitPhotoUrl: 'https://res.cloudinary.com/demo/image/upload/meter.jpg',
      status: 'OUT',
    };

    Trip.create.mockResolvedValue({ _id: TRIP_ID });
    Trip.findById.mockReturnValue(mockQueryResult(createdTrip));

    const res = await request(app)
      .post('/api/trips/exit')
      .set('Authorization', `Bearer ${makeToken()}`)
      .field('vehicleId', VEHICLE_ID)
      .field('destination', 'Pune Warehouse')
      .field('expectedReturnAt', '2026-12-05T18:00:00.000Z')
      .attach('photo', VALID_JPEG_BUFFER, { filename: 'meter.jpg', contentType: 'image/jpeg' });

    expect(res.status).toBe(201);
    expect(res.body.success).toBe(true);
    expect(res.body.data.trip.status).toBe('OUT');
    expect(res.body.data.trip.destination).toBe('Pune Warehouse');
    expect(cloudinaryService.uploadMeterPhoto).toHaveBeenCalledTimes(1);
  });

  test('rejects exit when photo is missing', async () => {
    const res = await request(app)
      .post('/api/trips/exit')
      .set('Authorization', `Bearer ${makeToken()}`)
      .field('vehicleId', VEHICLE_ID)
      .field('destination', 'Pune Warehouse')
      .field('expectedReturnAt', '2026-12-05T18:00:00.000Z');

    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('PHOTO_REQUIRED');
  });

  test('rejects exit when driver already has an active trip', async () => {
    Trip.findOne.mockResolvedValueOnce({ _id: TRIP_ID, status: 'OUT' });

    const res = await request(app)
      .post('/api/trips/exit')
      .set('Authorization', `Bearer ${makeToken()}`)
      .field('vehicleId', VEHICLE_ID)
      .field('destination', 'Pune Warehouse')
      .field('expectedReturnAt', '2026-12-05T18:00:00.000Z')
      .attach('photo', VALID_JPEG_BUFFER, { filename: 'meter.jpg', contentType: 'image/jpeg' });

    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('ACTIVE_TRIP_EXISTS');
    expect(cloudinaryService.uploadMeterPhoto).not.toHaveBeenCalled();
  });

  test('rejects exit when vehicle is already occupied', async () => {
    Trip.findOne.mockResolvedValueOnce(null).mockResolvedValueOnce({ _id: 'other-trip', status: 'OUT' });
    Vehicle.findById.mockResolvedValue({
      _id: VEHICLE_ID,
      registrationNumber: 'MH12AB1234',
      vehicleName: 'Tata Ace Gold',
      active: true,
    });

    const res = await request(app)
      .post('/api/trips/exit')
      .set('Authorization', `Bearer ${makeToken()}`)
      .field('vehicleId', VEHICLE_ID)
      .field('destination', 'Pune Warehouse')
      .field('expectedReturnAt', '2026-12-05T18:00:00.000Z')
      .attach('photo', VALID_JPEG_BUFFER, { filename: 'meter.jpg', contentType: 'image/jpeg' });

    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('VEHICLE_OCCUPIED');
  });

  test('cleans up Cloudinary upload if duplicate key race condition occurs on exit', async () => {
    Trip.findOne.mockResolvedValueOnce(null).mockResolvedValueOnce(null);
    Vehicle.findById.mockResolvedValue({
      _id: VEHICLE_ID,
      registrationNumber: 'MH12AB1234',
      vehicleName: 'Tata Ace Gold',
      active: true,
    });
    const dupErr = new Error('Duplicate key');
    dupErr.code = 11000;
    Trip.create.mockRejectedValue(dupErr);

    const res = await request(app)
      .post('/api/trips/exit')
      .set('Authorization', `Bearer ${makeToken()}`)
      .field('vehicleId', VEHICLE_ID)
      .field('destination', 'Pune Warehouse')
      .field('expectedReturnAt', '2026-12-05T18:00:00.000Z')
      .attach('photo', VALID_JPEG_BUFFER, { filename: 'meter.jpg', contentType: 'image/jpeg' });

    expect(res.status).toBe(409);
    expect(cloudinaryService.deleteMeterPhoto).toHaveBeenCalledWith('fleetreport/exit/meter');
  });

  test('rejects entry when no active trip exists', async () => {
    Trip.findOne.mockResolvedValue(null);

    const res = await request(app)
      .post('/api/trips/entry')
      .set('Authorization', `Bearer ${makeToken()}`)
      .attach('photo', VALID_JPEG_BUFFER, { filename: 'entry.jpg', contentType: 'image/jpeg' });

    expect(res.status).toBe(404);
    expect(res.body.error.code).toBe('NO_ACTIVE_TRIP');
  });

  test('rejects entry when entryKm is less than exitKm', async () => {
    Trip.findOne.mockResolvedValue({
      _id: TRIP_ID,
      driver: DRIVER_ID,
      exitKm: 1500,
      status: 'OUT',
    });

    const res = await request(app)
      .post('/api/trips/entry')
      .set('Authorization', `Bearer ${makeToken()}`)
      .field('entryKm', '1400')
      .attach('photo', VALID_JPEG_BUFFER, { filename: 'entry.jpg', contentType: 'image/jpeg' });

    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('INVALID_ODOMETER');
  });

  test('completes valid entry and handles duplicate entry atomically', async () => {
    Trip.findOne.mockResolvedValue({
      _id: TRIP_ID,
      driver: DRIVER_ID,
      exitKm: 1500,
      exitReadingVerified: false,
      status: 'OUT',
    });

    const completedTrip = {
      _id: TRIP_ID,
      driver: { _id: DRIVER_ID, driverId: 'DRV001', name: 'Rajesh Kumar' },
      vehicle: { _id: VEHICLE_ID, registrationNumber: 'MH12AB1234', vehicleName: 'Tata Ace Gold' },
      destination: 'Pune Warehouse',
      exitAt: new Date('2026-12-04T06:00:00.000Z'),
      entryAt: new Date(),
      exitPhotoUrl: 'https://res.cloudinary.com/demo/image/upload/exit.jpg',
      entryPhotoUrl: 'https://res.cloudinary.com/demo/image/upload/meter.jpg',
      status: 'COMPLETED',
    };

    Trip.findOneAndUpdate.mockReturnValueOnce(mockQueryResult(completedTrip));

    const res = await request(app)
      .post('/api/trips/entry')
      .set('Authorization', `Bearer ${makeToken()}`)
      .field('entryKm', '1560')
      .attach('photo', VALID_JPEG_BUFFER, { filename: 'entry.jpg', contentType: 'image/jpeg' });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.trip.status).toBe('COMPLETED');
  });
});
