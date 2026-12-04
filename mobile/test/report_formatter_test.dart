import 'package:flutter_test/flutter_test.dart';
import 'package:fleetreport/core/utils/report_formatter.dart';
import 'package:fleetreport/models/trip.dart';

void main() {
  group('TripReportFormatter', () {
    test('formats completed trip with full data, Indian numbers, and fuel/avg',
        () {
      final trip = Trip(
        id: 't1',
        driverId: 'd1',
        driverCode: 'DRV001',
        driverName: 'Ramesh Patel',
        vehicleId: 'v1',
        vehicleRegistration: 'GJ01AB1234',
        vehicleName: 'Innova',
        destination: 'Ahmedabad -> Surat',
        destinations: const ['Ahmedabad', 'Surat'],
        exitAt: DateTime.utc(2026, 12, 4, 3, 45),
        exitPhotoUrl: 'https://example.com/exit.jpg',
        exitKm: 45210,
        startFuelLiters: 40,
        entryAt: DateTime.utc(2026, 12, 4, 13, 10),
        entryPhotoUrl: 'https://example.com/entry.jpg',
        entryKm: 45642,
        endFuelLiters: 22,
        suggestedAverage: 23.8,
        manualAverage: 24.0,
        attachments: const [
          TripAttachment(
            label: 'Petrol Slip',
            photoUrl: 'https://example.com/p.jpg',
          ),
          TripAttachment(
            label: 'Toll Receipt',
            photoUrl: 'https://example.com/t.jpg',
          ),
        ],
        distanceKm: 432,
        status: 'COMPLETED',
      );

      final formatted = TripReportFormatter.formatForShare(trip);

      expect(formatted, contains('🚛 *TRIP REPORT*'));
      expect(formatted, contains('👤 *Driver:* Ramesh Patel (DRV001)'));
      expect(formatted, contains('Company ➜ Ahmedabad ➜ Surat ➜ Company'));
      expect(formatted, contains('Start: 45,210 km | End: 45,642 km'));
      expect(formatted, contains('📏 *Total: 432 km*'));
      expect(formatted, contains('Start: 40 L | End: 22 L | Used: 18 L'));
      expect(formatted, contains('📊 Avg: *24.0 km/L* (suggested 23.8)'));
      expect(formatted, contains('🧾 *Slips:* Petrol Slip, Toll Receipt (2)'));
      expect(formatted, isNot(contains('null')));
    });

    test('omits missing optional values cleanly without printing null', () {
      final trip = Trip(
        id: 't2',
        driverId: 'd1',
        driverCode: 'DRV002',
        driverName: 'Suresh Patel',
        vehicleId: 'v1',
        vehicleRegistration: 'MH12AB1234',
        vehicleName: 'Tata Ace Gold',
        destination: 'Nashik Hub',
        exitAt: DateTime.utc(2026, 12, 4, 4, 30),
        exitPhotoUrl: 'https://example.com/exit.jpg',
        status: 'OUT',
      );

      final formatted = TripReportFormatter.formatForShare(trip);

      expect(formatted, contains('Company ➜ Nashik Hub'));
      expect(formatted, isNot(contains('null')));
      expect(formatted, isNot(contains('Distance')));
      expect(formatted, isNot(contains('Fuel')));
      expect(formatted, isNot(contains('Slips')));
    });

    test('handles multiple destinations and long names without crashing', () {
      final trip = Trip(
        id: 't3',
        driverId: 'd1',
        driverCode: 'DRV009',
        driverName: 'Very Long Driver Name For Testing Wrapping Behavior',
        vehicleId: 'v1',
        vehicleRegistration: 'MH14XY9999',
        vehicleName: 'Ashok Leyland Dost Plus Extra Long Model',
        destination: 'Pune -> Nashik -> Surat',
        destinations: const ['Pune', 'Nashik', 'Surat'],
        exitAt: DateTime.utc(2026, 12, 4, 4, 30),
        exitPhotoUrl: 'https://example.com/exit.jpg',
        status: 'OUT',
      );

      final formatted = TripReportFormatter.formatForShare(trip);
      expect(formatted, contains('Company ➜ Pune ➜ Nashik ➜ Surat'));
      expect(formatted.split('\n').length, lessThanOrEqualTo(25));
    });
  });
}
