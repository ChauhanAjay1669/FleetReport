import 'package:flutter_test/flutter_test.dart';
import 'package:fleetreport/core/utils/report_formatter.dart';
import 'package:fleetreport/models/trip.dart';

void main() {
  group('TripReportFormatter', () {
    test('formats completed trip with verified distance', () {
      final trip = Trip(
        id: 't1',
        driverId: 'd1',
        driverCode: 'DRV001',
        driverName: 'Rajesh Kumar',
        vehicleId: 'v1',
        vehicleRegistration: 'MH12AB1234',
        vehicleName: 'Tata Ace Gold',
        destination: 'Pune Warehouse',
        expectedReturnAt: DateTime.utc(2026, 12, 4, 14, 0),
        exitAt: DateTime.utc(2026, 12, 4, 4, 30),
        exitPhotoUrl: 'https://example.com/exit.jpg',
        entryAt: DateTime.utc(2026, 12, 4, 12, 0),
        entryPhotoUrl: 'https://example.com/entry.jpg',
        distanceKm: 75.5,
        status: 'COMPLETED',
      );

      final formatted = TripReportFormatter.formatForShare(trip);

      expect(formatted, contains('FLEETREPORT — VEHICLE MOVEMENT REPORT'));
      expect(formatted, contains('Driver: Rajesh Kumar (DRV001)'));
      expect(formatted, contains('Vehicle: MH12AB1234 (Tata Ace Gold)'));
      expect(formatted, contains('Destination: Pune Warehouse'));
      expect(formatted, contains('Status: COMPLETED'));
      expect(formatted, contains('Exit Time: 04 Dec 2026, 10:00 AM IST'));
      expect(formatted, contains('Entry Time: 04 Dec 2026, 05:30 PM IST'));
      expect(formatted, contains('Verified Distance: 75.5 km'));
    });

    test('formats active OUT trip with expected return', () {
      final trip = Trip(
        id: 't2',
        driverId: 'd1',
        driverCode: 'DRV001',
        driverName: 'Rajesh Kumar',
        vehicleId: 'v1',
        vehicleRegistration: 'MH12AB1234',
        vehicleName: 'Tata Ace Gold',
        destination: 'Nashik Hub',
        expectedReturnAt: DateTime.utc(2026, 12, 4, 14, 0),
        exitAt: DateTime.utc(2026, 12, 4, 4, 30),
        exitPhotoUrl: 'https://example.com/exit.jpg',
        status: 'OUT',
      );

      final formatted = TripReportFormatter.formatForShare(trip);

      expect(formatted, contains('Status: OUT'));
      expect(formatted, contains('Expected Return:'));
      expect(formatted, isNot(contains('Verified Distance:')));
    });
  });
}
