import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fleetreport/models/trip.dart';
import 'package:fleetreport/widgets/trip_report_card.dart';

void main() {
  testWidgets('TripReportCard renders vehicle, driver, route, and stats',
      (tester) async {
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
      manualAverage: 24.0,
      status: 'COMPLETED',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TripReportCard(trip: trip),
          ),
        ),
      ),
    );

    expect(find.text('FLEETREPORT'), findsOneWidget);
    expect(find.text('GJ01AB1234 • Innova'), findsOneWidget);
    expect(find.text('Driver: Ramesh Patel (DRV001)'), findsOneWidget);
    expect(find.text('432 km'), findsOneWidget);
    expect(find.text('18 L'), findsOneWidget);
    expect(find.text('24.0 km/L'), findsOneWidget);
  });
}
