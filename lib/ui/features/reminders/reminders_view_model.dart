import 'package:flutter/foundation.dart';

import '../../../data/repositories/reminders_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../../domain/models/reminder.dart';

class RemindersViewModel extends ChangeNotifier {
  RemindersViewModel(this._repository, this._settings, this._notifications);

  static const _testedKey = 'reminders_tested';

  final RemindersRepository _repository;
  final SettingsRepository _settings;
  final NotificationService _notifications;

  List<Reminder> upcoming = const [];
  List<Reminder> past = const [];
  bool notificationsEnabled = true;
  BackgroundAccess background = const BackgroundAccess();
  bool _tested = true;
  bool hasLoaded = false;
  bool failed = false;
  bool _disposed = false;

  /// True until the user goes through the setup on phones that need it.
  bool get needsSetup =>
      !_tested &&
      (background.needsAutostart || !background.batteryUnrestricted);

  Future<void> load() async {
    try {
      final all = await _repository.getAll();
      upcoming = all.where((reminder) => reminder.isUpcoming).toList()
        ..sort((a, b) => a.nextAt.compareTo(b.nextAt));
      past = all.reversed.where((reminder) => !reminder.isUpcoming).toList();
      _tested = await _settings.read(_testedKey) != null;
      hasLoaded = true;
      failed = false;
    } catch (error) {
      debugPrint('could not load the reminders: $error');
      failed = true;
    }
    notificationsEnabled = await _notifications.areEnabled();
    background = await _notifications.background();
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> save(Reminder reminder) async {
    await _repository.save(reminder);
    await _notifications.sync();
    await load();
  }

  Future<void> delete(Reminder reminder) async {
    await _repository.delete(reminder.id!);
    await _notifications.sync();
    await load();
  }

  Future<void> scheduleTest() async {
    await _settings.write(_testedKey, 'yes');
    await _notifications.clearLate();
    await save(
      Reminder(
        text: 'Prueba de D4G: los avisos funcionan',
        due: DateTime.now().add(const Duration(minutes: 1)),
      ),
    );
  }

  Future<void> openAutostart() => _notifications.openAutostart();
  Future<void> requestBattery() => _notifications.requestBattery();
  Future<void> openAppDetails() => _notifications.openAppDetails();
  Future<void> openNotificationSettings() => _notifications.openSettings();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
