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
    } else if (trip.expectedReturnAt != null) {
      buffer.writeln(
        'Expected Return: ${IstDateFormatter.formatDateTime(trip.expectedReturnAt)}',
      );
    }

    if (trip.distanceKm != null) {
      buffer.writeln(
        'Verified Distance: ${trip.distanceKm!.toStringAsFixed(1)} km',
      );
    } else if (trip.exitKm != null &&
        trip.entryKm != null &&
        trip.entryKm! >= trip.exitKm!) {
      buffer.writeln(
        'Distance: ${(trip.entryKm! - trip.exitKm!).toStringAsFixed(1)} km',
      );
    }

    if (trip.startFuelLiters != null || trip.endFuelLiters != null) {
      buffer.writeln(
        'Fuel (L): Start ${trip.startFuelLiters?.toStringAsFixed(1) ?? '-'} L | End ${trip.endFuelLiters?.toStringAsFixed(1) ?? '-'} L',
      );
    }

    if (trip.manualAverage != null) {
      buffer.writeln(
        'Reported Avg: ${trip.manualAverage!.toStringAsFixed(2)} km/L',
      );
    } else if (trip.suggestedAverage != null) {
      buffer.writeln(
        'Suggested Avg: ${trip.suggestedAverage!.toStringAsFixed(2)} km/L',
      );
    }

    if (trip.attachments.isNotEmpty) {
      final labels = trip.attachments.map((a) => a.label).join(', ');
      buffer.writeln('Slips/Photos: $labels');
    }

    buffer.write('----------------------------------------');
    return buffer.toString();
  }
}
