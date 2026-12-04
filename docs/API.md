# FleetReport Backend API Reference

Base URL: `https://<your-backend-url>`

All protected endpoints require header:
`Authorization: Bearer <jwt_token>`

## Health Check

- `GET /health` — Returns `{ success: true, status: "ok", timestamp }`.

## Authentication

- `POST /api/auth/driver-login`
  - Body: `{ "driverId": "DRV001", "pin": "1234" }`
  - Response `200`: `{ success: true, data: { token, expiresIn, driver: { id, driverId, name, active } } }`
- `GET /api/auth/me` (Protected)
  - Response `200`: `{ success: true, data: { driver } }`

## Vehicles

- `GET /api/vehicles/available` (Protected)
  - Returns active vehicles not currently assigned to an `OUT` trip.

## Trips

- `POST /api/trips/exit` (Protected, `multipart/form-data`)
  - Fields: `vehicleId` (required), `destination` (required), `expectedReturnAt` (ISO-8601, required), `exitKm` (optional), `exitFuelReading` (optional), `photo` (JPEG/PNG/WebP image file <= 8 MB, required).
  - Response `201`: `{ success: true, data: { trip } }`
- `GET /api/trips/active` (Protected)
  - Response `200`: `{ success: true, data: { activeTrip, recentTrip } }`
- `POST /api/trips/entry` (Protected, `multipart/form-data`)
  - Fields: `entryKm` (optional), `entryFuelReading` (optional), `photo` (JPEG/PNG/WebP image file <= 8 MB, required).
  - Response `200`: `{ success: true, data: { trip } }`
- `GET /api/trips/:id` (Protected, driver-owned only)
  - Response `200`: `{ success: true, data: { trip } }`
