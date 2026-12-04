import 'package:intl/intl.dart';

class IstDateFormatter {
  IstDateFormatter._();

  static const Duration _istOffset = Duration(hours: 5, minutes: 30);

  /// Converts a UTC [DateTime] to Asia/Kolkata (+05:30) wall-clock time.
  static DateTime toIst(DateTime dateTime) {
    return dateTime.toUtc().add(_istOffset);
  }

  /// Formats a [DateTime] in Asia/Kolkata as e.g. "04 Dec 2026, 01:15 PM IST".
  static String formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return '—';
    final ist = toIst(dateTime);
    return '${DateFormat('dd MMM yyyy, hh:mm a').format(ist)} IST';
  }

  /// Formats a [DateTime] in Asia/Kolkata as e.g. "04 Dec, 01:15 PM".
  static String formatCompact(DateTime? dateTime) {
    if (dateTime == null) return '—';
    final ist = toIst(dateTime);
    return DateFormat('dd MMM, hh:mm a').format(ist);
  }
}
