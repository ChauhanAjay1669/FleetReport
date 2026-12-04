const bcrypt = require('bcryptjs');
const mongoose = require('mongoose');
const { connectDB } = require('../config/db');
const Driver = require('../models/Driver');
const Vehicle = require('../models/Vehicle');

async function seed() {
  await connectDB();

  const sampleDrivers = [
    { driverId: 'DRV001', name: 'Rajesh Kumar', pin: '1234', active: true },
    { driverId: 'DRV002', name: 'Suresh Patel', pin: '5678', active: true },
    { driverId: 'DRV003', name: 'Amit Sharma', pin: '9012', active: false },
    { driverId: 'DRV004', name: 'Vikram Singh', pin: '4321', active: true },
    { driverId: 'DRV005', name: 'Manoj Verma', pin: '8765', active: true },
  ];

  for (const d of sampleDrivers) {
    const pinHash = await bcrypt.hash(d.pin, 12);
    await Driver.findOneAndUpdate(
      { driverId: d.driverId },
      {
        $set: {
          driverId: d.driverId,
          name: d.name,
          pinHash,
          active: d.active,
        },
      },
      { upsert: true, new: true }
    );
  }

  const sampleVehicles = [
    { registrationNumber: 'MH12AB1234', vehicleName: 'Tata Ace Gold', active: true },
    { registrationNumber: 'MH12CD5678', vehicleName: 'Mahindra Bolero Pik-Up', active: true },
    { registrationNumber: 'MH14EF9012', vehicleName: 'Ashok Leyland Dost+', active: true },
    { registrationNumber: 'MH01GH3456', vehicleName: 'Maruti Suzuki Super Carry', active: true },
    { registrationNumber: 'MH04JK7890', vehicleName: 'Eicher Pro 2049', active: true },
  ];

  for (const v of sampleVehicles) {
    await Vehicle.findOneAndUpdate(
      { registrationNumber: v.registrationNumber },
      {
        $set: {
          registrationNumber: v.registrationNumber,
          vehicleName: v.vehicleName,
          active: v.active,
        },
      },
      { upsert: true, new: true }
    );
  }

  console.log('Seeded sample drivers and vehicles successfully.');
  await mongoose.disconnect();
}

seed().catch((err) => {
  console.error('Seed failed:', err.message);
  process.exit(1);
});
