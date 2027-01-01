import 'package:flutter/material.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../core/format/dates.dart';

/// How often the summary goes out. The names are stored.
enum SummaryFrequency {
  off('Nunca'),
  daily('Cada dia'),
  weekly('Los lunes');

  const SummaryFrequency(this.label);

  final String label;
}

class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel(this._settings, this._notifications);

  // The phone side reads these same keys.
  static const _alertsKey = 'bill_alerts';
  static const _timeKey = 'bill_alerts_time';
  static const _summaryKey = 'summary';
  static const _staleTasksKey = 'stale_tasks';
  static const _digestTimeKey = 'digest_time';

  final SettingsRepository _settings;
  final NotificationService _notifications;
  bool _disposed = false;

  bool billAlerts = true;
  TimeOfDay billAlertsTime = const TimeOfDay(hour: 10, minute: 0);
  SummaryFrequency summary = SummaryFrequency.daily;
  bool staleTasks = true;
  TimeOfDay digestTime = const TimeOfDay(hour: 9, minute: 0);
  bool notificationsEnabled = true;

  Future<void> load() async {
    try {
      billAlerts = await _settings.read(_alertsKey) != 'off';
      billAlertsTime = await _readTime(_timeKey) ?? billAlertsTime;
      if (await _settings.read(_summaryKey) case final name?) {
        summary = SummaryFrequency.values.byName(name);
      }
      staleTasks = await _settings.read(_staleTasksKey) != 'off';
      digestTime = await _readTime(_digestTimeKey) ?? digestTime;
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

  Future<void> setSummary(SummaryFrequency frequency) =>
      _write(_summaryKey, frequency.name);

  Future<void> setStaleTasks(bool enabled) =>
      _write(_staleTasksKey, enabled ? 'on' : 'off');

  Future<void> setDigestTime(TimeOfDay time) =>
      _write(_digestTimeKey, formatTimeOfDay(time));

  Future<TimeOfDay?> _readTime(String key) async {
    final stored = await _settings.read(key);
    if (stored == null) {
      return null;
    }
    final [hour, minute] = stored.split(':').map(int.parse).toList();
    return TimeOfDay(hour: hour, minute: minute);
  }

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
