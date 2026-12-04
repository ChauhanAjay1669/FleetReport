const request = require('supertest');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const app = require('../src/app');
const Driver = require('../src/models/Driver');
const { config } = require('../src/config/env');

jest.mock('../src/models/Driver');

describe('Auth API', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  test('logs in with valid Driver ID and PIN without exposing pinHash', async () => {
    const pinHash = await bcrypt.hash('1234', 10);
    const mockDriver = {
      _id: '507f1f77bcf86cd799439011',
      driverId: 'DRV001',
      name: 'Rajesh Kumar',
      pinHash,
      active: true,
      toSafeJSON() {
        return {
          id: this._id,
          driverId: this.driverId,
          name: this.name,
          active: this.active,
        };
      },
    };

    Driver.findOne.mockReturnValue({
      select: jest.fn().mockResolvedValue(mockDriver),
    });

    const res = await request(app)
      .post('/api/auth/driver-login')
      .send({ driverId: 'drv001', pin: '1234' });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.token).toBeTruthy();
    expect(res.body.data.driver).toEqual({
      id: '507f1f77bcf86cd799439011',
      driverId: 'DRV001',
      name: 'Rajesh Kumar',
      active: true,
    });
    expect(res.body.data.driver.pinHash).toBeUndefined();
  });

  test('rejects invalid PIN with 401', async () => {
    const pinHash = await bcrypt.hash('1234', 10);
    Driver.findOne.mockReturnValue({
      select: jest.fn().mockResolvedValue({
        _id: '507f1f77bcf86cd799439011',
        driverId: 'DRV001',
        name: 'Rajesh Kumar',
        pinHash,
        active: true,
      }),
    });

    const res = await request(app)
      .post('/api/auth/driver-login')
      .send({ driverId: 'DRV001', pin: '9999' });

    expect(res.status).toBe(401);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe('INVALID_CREDENTIALS');
  });

  test('rejects inactive driver with 403', async () => {
    const pinHash = await bcrypt.hash('1234', 10);
    Driver.findOne.mockReturnValue({
      select: jest.fn().mockResolvedValue({
        _id: '507f1f77bcf86cd799439012',
        driverId: 'DRV003',
        name: 'Amit Sharma',
        pinHash,
        active: false,
      }),
    });

    const res = await request(app)
      .post('/api/auth/driver-login')
      .send({ driverId: 'DRV003', pin: '1234' });

    expect(res.status).toBe(403);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe('DRIVER_INACTIVE');
  });

  test('rejects expired JWT token with 401 TOKEN_EXPIRED', async () => {
    const expiredToken = jwt.sign(
      { sub: '507f1f77bcf86cd799439011', driverId: 'DRV001' },
      config.jwtSecret,
      { expiresIn: -10 }
    );

    const res = await request(app)
      .get('/api/auth/me')
      .set('Authorization', `Bearer ${expiredToken}`);

    expect(res.status).toBe(401);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe('TOKEN_EXPIRED');
  });
});
