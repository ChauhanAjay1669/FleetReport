const request = require('supertest');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const app = require('../src/app');
const Driver = require('../src/models/Driver');
const Vehicle = require('../src/models/Vehicle');
const Trip = require('../src/models/Trip');
const Attendance = require('../src/models/Attendance');
const AuditLog = require('../src/models/AuditLog');
const { config } = require('../src/config/env');

jest.mock('../src/models/Driver');
jest.mock('../src/models/Vehicle');
jest.mock('../src/models/Trip');
jest.mock('../src/models/Attendance');
jest.mock('../src/models/AuditLog');
jest.mock('../src/services/cloudinaryService');

const DRIVER_OID = '507f1f77bcf86cd799439011';
const ADMIN_OID = '507f1f77bcf86cd799439099';
const VEHICLE_OID = '507f1f77bcf86cd799439022';
const VALID_JPEG = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01]);

function makeToken(sub, role = 'driver', driverId = 'DRV001') {
  return jwt.sign({ sub, driverId, role }, config.jwtSecret, { expiresIn: '1h' });
}

describe('Phase 6 Enterprise Integration Flows', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    AuditLog.create.mockResolvedValue({});
  });

  test('signup creates PENDING driver without JWT; admin approve allows login', async () => {
    Driver.findOne.mockResolvedValueOnce(null);
    const createdDoc = {
      _id: DRIVER_OID,
      driverId: 'DRV999',
      name: 'New Driver',
      role: 'driver',
      status: 'PENDING',
      active: true,
      toSafeJSON() {
        return {
          id: this._id,
          driverId: this.driverId,
          name: this.name,
          role: this.role,
          status: this.status,
          active: this.active,
        };
      },
    };
    Driver.create.mockResolvedValueOnce(createdDoc);

    const signupRes = await request(app)
      .post('/api/auth/driver-signup')
      .send({ driverId: 'DRV999', name: 'New Driver', pin: '1234' });

    expect(signupRes.status).toBe(201);
    expect(signupRes.body.data.token).toBeUndefined();
    expect(signupRes.body.data.driver.status).toBe('PENDING');
    expect(signupRes.body.message).toMatch(/waiting for admin approval/i);

    // Pending driver cannot log in
    const pinHash = await bcrypt.hash('1234', 10);
    Driver.findOne.mockReturnValueOnce({
      select: jest.fn().mockResolvedValue({
        ...createdDoc,
        pinHash,
        save: jest.fn(),
      }),
    });
    const pendingLogin = await request(app)
      .post('/api/auth/driver-login')
      .send({ driverId: 'DRV999', pin: '1234' });
    expect(pendingLogin.status).toBe(403);
    expect(pendingLogin.body.error.code).toBe('ACCOUNT_PENDING');

    // Admin approves driver
    Driver.findById
      .mockResolvedValueOnce({
        _id: ADMIN_OID,
        driverId: 'ADMIN001',
        role: 'admin',
        status: 'APPROVED',
        active: true,
      })
      .mockResolvedValueOnce({
        ...createdDoc,
        save: jest.fn().mockResolvedValue(true),
      });

    const approveRes = await request(app)
      .patch(`/api/admin/drivers/${DRIVER_OID}/approve`)
      .set('Authorization', `Bearer ${makeToken(ADMIN_OID, 'admin', 'ADMIN001')}`);
    expect(approveRes.status).toBe(200);
    expect(approveRes.body.data.driver.status).toBe('APPROVED');
  });

  test('suspended driver is blocked immediately even with an existing valid JWT', async () => {
    Driver.findById.mockResolvedValue({
      _id: DRIVER_OID,
      driverId: 'DRV001',
      role: 'driver',
      status: 'SUSPENDED',
      active: true,
    });

    const res = await request(app)
      .get('/api/auth/me')
      .set('Authorization', `Bearer ${makeToken(DRIVER_OID)}`);
    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('ACCOUNT_SUSPENDED');
  });

  test('normal driver accessing admin-only route receives 403 FORBIDDEN', async () => {
    Driver.findById.mockResolvedValue({
      _id: DRIVER_OID,
      driverId: 'DRV001',
      role: 'driver',
      status: 'APPROVED',
      active: true,
    });

    const res = await request(app)
      .get('/api/admin/dashboard')
      .set('Authorization', `Bearer ${makeToken(DRIVER_OID)}`);
    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('FORBIDDEN');
  });

  test('attendance check-out is blocked if driver has an active OUT trip', async () => {
    Driver.findById.mockResolvedValue({
      _id: DRIVER_OID,
      driverId: 'DRV001',
      role: 'driver',
      status: 'APPROVED',
      active: true,
    });
    Attendance.findOne.mockResolvedValue({
      status: 'PRESENT',
      checkInAt: new Date(),
      checkOutAt: null,
    });
    Trip.findOne.mockResolvedValue({ _id: 't1', status: 'OUT' });

    const res = await request(app)
      .post('/api/attendance/check-out')
      .set('Authorization', `Bearer ${makeToken(DRIVER_OID)}`);
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('ACTIVE_TRIP_EXISTS');
  });

  test('exit trip is blocked when driver has not checked in today', async () => {
    Driver.findById.mockResolvedValue({
      _id: DRIVER_OID,
      driverId: 'DRV001',
      role: 'driver',
      status: 'APPROVED',
      active: true,
    });
    Attendance.findOne.mockResolvedValue(null);

    const res = await request(app)
      .post('/api/trips/exit')
      .set('Authorization', `Bearer ${makeToken(DRIVER_OID)}`)
      .field('vehicleId', VEHICLE_OID)
      .field('destination', 'Surat')
      .attach('photo', VALID_JPEG, 'meter.jpg');

    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('ATTENDANCE_REQUIRED');
  });

  test('exitKm less than vehicle.lastKnownKm is rejected with 400', async () => {
    Driver.findById.mockResolvedValue({
      _id: DRIVER_OID,
      driverId: 'DRV001',
      role: 'driver',
      status: 'APPROVED',
      active: true,
    });
    Attendance.findOne.mockResolvedValue({ status: 'PRESENT' });
    Trip.findOne.mockResolvedValue(null);
    Vehicle.findById.mockResolvedValue({
      _id: VEHICLE_OID,
      registrationNumber: 'GJ01AB1234',
      vehicleName: 'Innova',
      lastKnownKm: 50000,
      active: true,
    });

    const res = await request(app)
      .post('/api/trips/exit')
      .set('Authorization', `Bearer ${makeToken(DRIVER_OID)}`)
      .field('vehicleId', VEHICLE_OID)
      .field('destination', 'Surat')
      .field('exitKm', '49000')
      .attach('photo', VALID_JPEG, 'meter.jpg');

    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('INVALID_ODOMETER');
  });

  test('admin availability endpoints compute live vehicle & driver status', async () => {
    Driver.findById.mockResolvedValue({
      _id: ADMIN_OID,
      driverId: 'ADMIN001',
      role: 'admin',
      status: 'APPROVED',
      active: true,
    });
    Vehicle.aggregate.mockResolvedValue([
      {
        _id: VEHICLE_OID,
        registrationNumber: 'GJ01AB1234',
        vehicleName: 'Innova',
        status: 'AVAILABLE',
        active: true,
        activeTrips: [
          {
            _id: 't1',
            destination: 'Surat',
            exitAt: new Date(),
            driverDoc: { name: 'Ramesh', driverId: 'DRV001' },
          },
        ],
      },
    ]);
    Driver.aggregate.mockResolvedValue([
      {
        _id: DRIVER_OID,
        driverId: 'DRV001',
        name: 'Ramesh',
        status: 'APPROVED',
        active: true,
        activeTrips: [],
        todayAttendance: [{ status: 'PRESENT', checkInAt: new Date() }],
      },
    ]);

    const vehRes = await request(app)
      .get('/api/admin/availability/vehicles')
      .set('Authorization', `Bearer ${makeToken(ADMIN_OID, 'admin', 'ADMIN001')}`);
    expect(vehRes.status).toBe(200);
    expect(vehRes.body.data.vehicles[0].liveStatus).toBe('ON_TRIP');

    const drvRes = await request(app)
      .get('/api/admin/availability/drivers')
      .set('Authorization', `Bearer ${makeToken(ADMIN_OID, 'admin', 'ADMIN001')}`);
    expect(drvRes.status).toBe(200);
    expect(drvRes.body.data.drivers[0].liveStatus).toBe('AVAILABLE');
  });
});
