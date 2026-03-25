import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';

const _key = 'notifications_enabled';

class NotificationsNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_key) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, enabled);
    if (enabled) {
      await NotificationService.scheduleDailyNotifications();
    } else {
      await NotificationService.cancelAll();
    }
  }
}

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, bool>(NotificationsNotifier.new);
