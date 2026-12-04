const request = require('supertest');
const jwt = require('jsonwebtoken');
const app = require('../src/app');
const Driver = require('../src/models/Driver');
const Trip = require('../src/models/Trip');
const { config } = require('../src/config/env');

jest.mock('../src/models/Driver');
jest.mock('../src/models/Trip');

const DRIVER_A = '507f1f77bcf86cd799439011';
const DRIVER_B = '507f1f77bcf86cd799439099';
const TRIP_ID = '507f1f77bcf86cd799439033';

function makeToken(sub) {
  return jwt.sign({ sub, driverId: 'DRV001' }, config.jwtSecret, { expiresIn: '1h' });
}

describe('Security & Authorization', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    Driver.findById.mockResolvedValue({
      _id: DRIVER_A,
      driverId: 'DRV001',
      name: 'Rajesh Kumar',
      active: true,
    });
  });

  test('blocks unauthorized access to protected routes', async () => {
    const res = await request(app).get('/api/vehicles/available');
    expect(res.status).toBe(401);
    expect(res.body.success).toBe(false);
  });

  test('prevents cross-driver trip access with 403 FORBIDDEN', async () => {
    Trip.findById.mockReturnValue({
      populate: jest.fn().mockReturnValue({
        populate: jest.fn().mockResolvedValue({
          _id: TRIP_ID,
          driver: { _id: DRIVER_B, driverId: 'DRV002', name: 'Suresh Patel' },
          vehicle: { _id: '507f1f77bcf86cd799439022', registrationNumber: 'MH12AB1234' },
          status: 'OUT',
        }),
      }),
    });

    const res = await request(app)
      .get(`/api/trips/${TRIP_ID}`)
      .set('Authorization', `Bearer ${makeToken(DRIVER_A)}`);

    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('FORBIDDEN');
  });

  test('rejects spoofed non-image upload via magic byte inspection', async () => {
    const fakeImageBuffer = Buffer.from('THIS_IS_NOT_A_REAL_JPEG_FILE_AT_ALL');

    const res = await request(app)
      .post('/api/trips/entry')
      .set('Authorization', `Bearer ${makeToken(DRIVER_A)}`)
      .attach('photo', fakeImageBuffer, { filename: 'fake.jpg', contentType: 'image/jpeg' });

    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('INVALID_IMAGE_CONTENT');
  });

  test('does not leak stack traces on unexpected errors', async () => {
    Trip.findOne.mockReturnValue({
      populate: jest.fn().mockReturnValue({
        populate: jest
          .fn()
          .mockRejectedValue(new Error('Database connection string mongodb+srv://secret')),
      }),
    });

    const res = await request(app)
      .get('/api/trips/active')
      .set('Authorization', `Bearer ${makeToken(DRIVER_A)}`);

    expect(res.status).toBe(500);
    expect(res.body.success).toBe(false);
    expect(JSON.stringify(res.body)).not.toContain('mongodb+srv');
    expect(res.body.stack).toBeUndefined();
  });
});
