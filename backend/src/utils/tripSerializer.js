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

  const destinations =
    Array.isArray(trip.destinations) && trip.destinations.length > 0
      ? trip.destinations
      : trip.destination
        ? [trip.destination]
        : [];

  return {
    id: trip._id.toString(),
    driver: driverObj,
    vehicle: vehicleObj,
    destination: trip.destination,
    destinations,
    expectedReturnAt: trip.expectedReturnAt ?? null,
    exitAt: trip.exitAt,
    exitPhotoUrl: trip.exitPhotoUrl,
    exitPhotoUploadedAt: trip.exitPhotoUploadedAt ?? trip.exitAt ?? null,
    exitKm: trip.exitKm ?? null,
    exitFuelReading: trip.exitFuelReading ?? null,
    startFuelLiters: trip.startFuelLiters ?? null,
    exitReadingVerified: Boolean(trip.exitReadingVerified),
    entryAt: trip.entryAt ?? null,
    entryPhotoUrl: trip.entryPhotoUrl ?? null,
    entryPhotoUploadedAt: trip.entryPhotoUploadedAt ?? trip.entryAt ?? null,
    entryKm: trip.entryKm ?? null,
    entryFuelReading: trip.entryFuelReading ?? null,
    endFuelLiters: trip.endFuelLiters ?? null,
    suggestedAverage: trip.suggestedAverage ?? null,
    manualAverage: trip.manualAverage ?? null,
    attachments: Array.isArray(trip.attachments)
      ? trip.attachments.map((a) => ({
          label: a.label,
          photoUrl: a.photoUrl,
          refuelLiters: a.refuelLiters ?? null,
          amountRs: a.amountRs ?? null,
          uploadedAt: a.uploadedAt ?? null,
        }))
      : [],
    entryReadingVerified: Boolean(trip.entryReadingVerified),
    distanceKm: trip.distanceKm ?? null,
    status: trip.status,
    createdAt: trip.createdAt,
    updatedAt: trip.updatedAt,
  };
}

module.exports = { serializeTrip };
