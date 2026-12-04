function serializeTrip(tripDoc) {
  if (!tripDoc) return null;
  const trip = tripDoc.toObject ? tripDoc.toObject() : tripDoc;

  const driverObj =
    trip.driver && typeof trip.driver === 'object' && trip.driver.driverId
      ? {
          id: trip.driver._id.toString(),
          driverId: trip.driver.driverId,
          name: trip.driver.name,
        }
      : { id: trip.driver ? trip.driver.toString() : null };

  const vehicleObj =
    trip.vehicle && typeof trip.vehicle === 'object' && trip.vehicle.registrationNumber
      ? {
          id: trip.vehicle._id.toString(),
          registrationNumber: trip.vehicle.registrationNumber,
          vehicleName: trip.vehicle.vehicleName,
        }
      : { id: trip.vehicle ? trip.vehicle.toString() : null };

  return {
    id: trip._id.toString(),
    driver: driverObj,
    vehicle: vehicleObj,
    destination: trip.destination,
    expectedReturnAt: trip.expectedReturnAt,
    exitAt: trip.exitAt,
    exitPhotoUrl: trip.exitPhotoUrl,
    exitKm: trip.exitKm ?? null,
    exitFuelReading: trip.exitFuelReading ?? null,
    exitReadingVerified: Boolean(trip.exitReadingVerified),
    entryAt: trip.entryAt ?? null,
    entryPhotoUrl: trip.entryPhotoUrl ?? null,
    entryKm: trip.entryKm ?? null,
    entryFuelReading: trip.entryFuelReading ?? null,
    entryReadingVerified: Boolean(trip.entryReadingVerified),
    distanceKm: trip.distanceKm ?? null,
    status: trip.status,
    createdAt: trip.createdAt,
    updatedAt: trip.updatedAt,
  };
}

module.exports = { serializeTrip };
