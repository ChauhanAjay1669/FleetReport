# FleetReport Setup & Deployment Guide

## 1. Prerequisites

- **Backend**: Node.js LTS (20+), MongoDB Atlas cluster, Cloudinary account.
- **Mobile**: Flutter SDK, Android SDK, Java 17.
- **CI/CD**: GitHub repository (`FleetReport`, private recommended).

## 2. Backend Configuration

1. Copy `backend/.env.example` to `backend/.env`.
2. Fill in your credentials:
   - `PORT=5000`
   - `MONGODB_URI=` (your MongoDB Atlas connection string)
   - `JWT_SECRET=` (a strong 64-character random string)
   - `CLOUDINARY_CLOUD_NAME=`
   - `CLOUDINARY_API_KEY=`
   - `CLOUDINARY_API_SECRET=`
   - `CLIENT_ORIGIN=` (comma-separated allowed web origins, if any)
3. Install dependencies and start:
   ```bash
   cd backend
   npm install
   npm run seed   # optional: creates sample drivers & vehicles
   npm start
   ```

## 3. Production Backend Hosting

GitHub hosts source code and releases, **not** the live Node.js API. Deploy `backend/` to a Node.js hosting provider such as **Render** (free tier available, HTTPS included), **Railway**, or **Fly.io**:

1. Connect the `FleetReport` repository and set the root directory to `backend`.
2. Set build command to `npm ci` and start command to `npm start`.
3. Add all environment variables from `backend/.env.example` (`NODE_ENV=production`).
4. Verify `GET https://<your-backend-url>/health` returns `{ "success": true, "status": "ok" }`.

## 4. Flutter Mobile Configuration

Pass the production backend URL at build time (never use `localhost` in release builds):

```bash
cd mobile
flutter pub get
flutter build apk --release --dart-define=API_BASE_URL=https://<your-backend-url>
```
