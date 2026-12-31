import 'package:flutter/material.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../core/format/dates.dart';

class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel(this._settings, this._notifications);

  // The phone side reads these same keys.
  static const _alertsKey = 'bill_alerts';
  static const _timeKey = 'bill_alerts_time';

  final SettingsRepository _settings;
  final NotificationService _notifications;
  bool _disposed = false;

  bool billAlerts = true;
  TimeOfDay billAlertsTime = const TimeOfDay(hour: 10, minute: 0);
  bool notificationsEnabled = true;

  Future<void> load() async {
    try {
      billAlerts = await _settings.read(_alertsKey) != 'off';
      if (await _settings.read(_timeKey) case final time?) {
        final [hour, minute] = time.split(':').map(int.parse).toList();
        billAlertsTime = TimeOfDay(hour: hour, minute: minute);
      }
    } catch (error) {
      debugPrint('could not read the settings: $error');
    }
    notificationsEnabled = await _notifications.areEnabled();
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> setBillAlerts(bool enabled) =>
      _write(_alertsKey, enabled ? 'on' : 'off');

  Future<void> setBillAlertsTime(TimeOfDay time) =>
      _write(_timeKey, formatTimeOfDay(time));

  Future<void> openNotificationSettings() => _notifications.openSettings();

  Future<void> _write(String key, String value) async {
    try {
      await _settings.write(key, value);
      await _notifications.sync();
    } catch (error) {
      debugPrint('could not store the settings: $error');
    }
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
