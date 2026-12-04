import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fleetreport/models/attendance.dart';
import 'package:fleetreport/models/driver.dart';
import 'package:fleetreport/screens/pending_approval_screen.dart';

void main() {
  test('Driver.fromJson parses role and status accurately', () {
    final admin = Driver.fromJson(const {
      'id': '1',
      'driverId': 'ADMIN001',
      'name': 'Fleet Admin',
      'role': 'admin',
      'status': 'APPROVED',
      'active': true,
    });
    expect(admin.isAdmin, isTrue);
    expect(admin.isPending, isFalse);

    final pending = Driver.fromJson(const {
      'id': '2',
      'driverId': 'DRV009',
      'name': 'New Driver',
      'role': 'driver',
      'status': 'PENDING',
      'active': true,
    });
    expect(pending.isAdmin, isFalse);
    expect(pending.isPending, isTrue);
  });

  test('AttendanceRecord.fromJson parses check-in and status', () {
    final rec = AttendanceRecord.fromJson(const {
      '_id': 'a1',
      'dateKey': '2026-12-04',
      'status': 'PRESENT',
      'checkInAt': '2026-12-04T04:00:00.000Z',
    });
    expect(rec.isPresent, isTrue);
    expect(rec.hasCheckedOut, isFalse);
  });

  testWidgets('PendingApprovalScreen shows approval message and Back button',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: PendingApprovalScreen()),
      ),
    );

    expect(find.text('Approval Pending'), findsOneWidget);
    expect(find.text('Back to Sign In'), findsOneWidget);
  });
}
