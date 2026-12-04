const mongoose = require('mongoose');
const { connectDB } = require('../config/db');
const Driver = require('../models/Driver');
const { DRIVER_ROLES, DRIVER_STATUS } = require('../models/Driver');

async function migrateDrivers() {
  await connectDB();

  const result = await Driver.updateMany(
    {
      $or: [
        { status: { $exists: false } },
        { status: null },
        { role: { $exists: false } },
        { role: null },
      ],
    },
    {
      $set: {
        status: DRIVER_STATUS.APPROVED,
        role: DRIVER_ROLES.DRIVER,
      },
    }
  );

  console.log(`Migration complete: ${result.modifiedCount} existing driver(s) updated to APPROVED.`);
  await mongoose.disconnect();
}

migrateDrivers().catch((err) => {
  console.error('Migration failed:', err.message);
  process.exit(1);
});
