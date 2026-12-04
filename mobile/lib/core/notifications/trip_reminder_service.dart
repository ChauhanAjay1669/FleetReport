import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class TripReminderService {
  TripReminderService._();

  static const int _tripReminderNotificationId = 1001;
  static const String _channelId = 'fleetreport_trip_reminders';
  static const String _channelName = 'Trip Reminders';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz.initializeTimeZones();
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const settings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings);

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      _initialized = true;
    } catch (_) {
      // Safe no-op in tests or unsupported environments.
    }
  }

  static Future<void> scheduleEightHourReminder({
    required String vehicleRegistration,
  }) async {
    try {
      await initialize();
      final scheduledTime = tz.TZDateTime.now(tz.local).add(
        const Duration(hours: 8),
      );
      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription:
            'Reminds drivers to close active trips after 8 hours.',
        importance: Importance.high,
        priority: Priority.high,
      );
      const details = NotificationDetails(android: androidDetails);

      await _plugin.zonedSchedule(
        _tripReminderNotificationId,
        'FleetReport — Trip Reminder ($vehicleRegistration)',
        'Agar aap trip close karna bhool gaye ho toh please submit your trip.',
        scheduledTime,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // Safe no-op if notification permission is denied or unavailable.
    }
  }

  static Future<void> cancelReminder() async {
    try {
      await _plugin.cancel(_tripReminderNotificationId);
    } catch (_) {
      // Safe no-op.
    }
  }
}
