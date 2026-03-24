import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _morningId = 1;
  static const int _afternoonId = 2;

  static Future<void> initialize() async {
    // Initialize timezones
    tz.initializeTimeZones();
    final timezoneInfo = await FlutterTimezone.getLocalTimezone();

    try {
      tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
      print('Timezone set to: ${timezoneInfo.identifier}');
    } catch (e) {
      print('Timezone error: $e');
      tz.setLocalLocation(tz.getLocation('UTC'));
    }

    // Android settings
    const androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');

    // iOS settings (FIXED)
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      defaultPresentAlert: true,
      defaultPresentBadge: true,
      defaultPresentSound: true,
    );

    // Initialize plugin
    await _plugin.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    // Request permissions
    await _requestPermissions();

    // Load preference
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('notifications_enabled') ?? true;

    if (enabled) {
      await scheduleDailyNotifications();
    }
  }

  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  static Future<void> _requestPermissions() async {
    // iOS/macOS permissions
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);

    // Android 13+ permissions
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static Future<void> scheduleDailyNotifications() async {
    await _scheduleDaily(
      id: _morningId,
      title: 'Mychanic',
      body: 'Got a vehicle issue? Let Mychanic help diagnose it.',
      hour: 10,
      minute: 00,
    );

    await _scheduleDaily(
      id: _afternoonId,
      title: 'Mychanic',
      body: 'Check in with Mychanic, your AI mechanic is ready to help!',
      hour: 14,
      minute: 00,
    );
  }

  // static Future<void> testNow() async {
  //   await _plugin.show(
  //     99,
  //     'Mychanic',
  //     'Notifications are working!',
  //     const NotificationDetails(
  //       android: AndroidNotificationDetails(
  //         'mychanic_daily',
  //         'Daily Reminders',
  //         importance: Importance.high,
  //         priority: Priority.high,
  //       ),
  //       iOS: DarwinNotificationDetails(),
  //     ),
  //   );
  // }

  static Future<void> _scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'mychanic_daily',
      'Daily Reminders',
      channelDescription: 'Daily reminders to use Mychanic',
      importance: Importance.high,
      priority: Priority.high,
    );

    const iosDetails = DarwinNotificationDetails();

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final now = tz.TZDateTime.now(tz.local);

    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    print('Scheduling notification $id at $scheduled');

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }
}