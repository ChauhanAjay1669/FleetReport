# FleetReport

**FleetReport** is a vehicle movement and trip reporting application for company drivers.

## Key Features

- **Driver Authentication**: Login with company-issued Driver ID and PIN (bcrypt-hashed, JWT-secured).
- **Vehicle Selection**: Fetch only active, currently available company vehicles.
- **Vehicle Exit Report**: Select vehicle, enter destination and expected return date/time, and capture a mandatory odometer + fuel meter photograph.
- **Vehicle Entry Report**: View active trip details, capture the return meter photograph, and complete the trip.
- **Authoritative Server Timestamps**: Official exit and entry timestamps are generated on the backend in UTC and displayed in `Asia/Kolkata` (IST).
- **WhatsApp / Android Share Sheet**: Share a formatted trip report (with photo when supported) via the Android Share Sheet.

## Project Structure

```text
FleetReport/
  mobile/              Flutter Android app (com.fleetreport.app)
  backend/             Node.js + Express + MongoDB Atlas + Cloudinary API
  .github/workflows/   GitHub Actions CI and automated APK release workflows
  docs/                Setup, API, Testing, and Release guides
  PROJECT_STATUS.md    Current build, verification, and deployment status
```

## Documentation

- [Setup & Deployment Guide](docs/SETUP.md)
- [Backend API Reference](docs/API.md)
- [Testing Guide](docs/TESTING.md)
- [Releases & Versioning Guide](docs/RELEASES.md)

## Roles & Access Control (v1.2.0)

- **Driver (`driver`)**: Self-signup creates a `PENDING` account until approved by an admin. Approved drivers can mark daily IST attendance, add/search shared vehicles, start/complete multi-destination trips, log fuel/mileage & slip photos, and share reports as PNG Image Card, WhatsApp Text, or A4 PDF.
- **Admin (`admin`)**: Full fleet console with Dashboard (60s auto-refresh), Driver Approvals (Pending / Approved / Rejected / Suspended), Live Vehicle & Driver Availability, Attendance Override, and Trip History + CSV Export.

## Environment Variables

| Variable | Description | Default |
|---|---|---|
| `MONGODB_URI` | MongoDB Atlas connection string | *(required)* |
| `JWT_SECRET` | JWT signing secret | *(required in prod)* |
| `CLOUDINARY_CLOUD_NAME` / `API_KEY` / `API_SECRET` | Cloudinary photo storage | *(required)* |
| `ADMIN_SEED_PIN` | PIN used by `seed.js` to create `ADMIN001` | — |
| `REQUIRE_ATTENDANCE_FOR_TRIP` | Require `PRESENT` attendance today before starting a trip | `true` |
| `OVERDUE_TRIP_HOURS` | Threshold (hours) for overdue `OUT` trips on Admin Dashboard | `12` |

## Key New Endpoints

- **Auth**: `POST /api/auth/driver-signup` (creates `PENDING` driver), `POST /api/auth/driver-login` (with 5-attempt / 15-min lockout)
- **Attendance**: `POST /api/attendance/check-in`, `POST /api/attendance/check-out`, `GET /api/attendance/today`, `GET /api/attendance/my?month=YYYY-MM`
- **Admin**:
  - `GET /api/admin/dashboard`
  - `GET /api/admin/drivers`, `PATCH /api/admin/drivers/:id/approve|reject|suspend|reactivate`, `POST /api/admin/drivers/:id/reset-pin`
  - `GET /api/admin/availability/vehicles`, `GET /api/admin/availability/drivers`, `PATCH /api/admin/vehicles/:id`
  - `GET /api/admin/attendance`, `PUT /api/admin/attendance`, `GET /api/admin/attendance/summary`
  - `GET /api/admin/trips`, `GET /api/admin/trips/export.csv`

## Production Migration

Run once after upgrading an existing database:

```bash
cd backend
node src/scripts/migrateDrivers.js
ADMIN_SEED_PIN=<your-strong-pin> node src/scripts/seed.js
```

## Screenshots

- Driver Home & Attendance Card • Vehicle Exit (Multi-Stop + Search/Add) • Branded PNG Trip Report Card • Admin Fleet Console
