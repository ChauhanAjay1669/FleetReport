import '../../models/trip.dart';
import 'date_formatter.dart';

class TripReportFormatter {
  TripReportFormatter._();

  static String formatForShare(Trip trip) {
    final buffer = StringBuffer()
      ..writeln('FLEETREPORT — VEHICLE MOVEMENT REPORT')
      ..writeln('----------------------------------------')
      ..writeln('Driver: ${trip.driverName} (${trip.driverCode})')
      ..writeln('Vehicle: ${trip.vehicleRegistration} (${trip.vehicleName})')
      ..writeln('Destination: ${trip.destination}')
      ..writeln('Status: ${trip.status}')
      ..writeln('Exit Time: ${IstDateFormatter.formatDateTime(trip.exitAt)}');

    if (trip.entryAt != null) {
      buffer.writeln(
        'Entry Time: ${IstDateFormatter.formatDateTime(trip.entryAt)}',
      );
    } else {
      buffer.writeln(
        'Expected Return: ${IstDateFormatter.formatDateTime(trip.expectedReturnAt)}',
      );
    }

    if (trip.distanceKm != null) {
      buffer.writeln(
        'Verified Distance: ${trip.distanceKm!.toStringAsFixed(1)} km',
      );
    }

    buffer.write('----------------------------------------');
    return buffer.toString();
  }
}
