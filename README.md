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
