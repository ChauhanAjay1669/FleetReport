import 'package:flutter_test/flutter_test.dart';
import 'package:fleetreport/core/utils/date_formatter.dart';

void main() {
  group('IstDateFormatter', () {
    test('converts UTC timestamp to Asia/Kolkata (+05:30)', () {
      final utc = DateTime.utc(2026, 12, 4, 7, 45);
      final formatted = IstDateFormatter.formatDateTime(utc);
      expect(formatted, '04 Dec 2026, 01:15 PM IST');
    });

    test('returns dash for null timestamp', () {
      expect(IstDateFormatter.formatDateTime(null), '—');
    });
  });
}
