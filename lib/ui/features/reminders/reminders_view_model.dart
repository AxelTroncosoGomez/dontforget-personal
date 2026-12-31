import 'package:flutter/foundation.dart';

import '../../../data/repositories/reminders_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../../domain/models/reminder.dart';

class RemindersViewModel extends ChangeNotifier {
  RemindersViewModel(this._repository, this._notifications);

  final RemindersRepository _repository;
  final NotificationService _notifications;

  List<Reminder> upcoming = const [];
  List<Reminder> past = const [];
  bool notificationsEnabled = true;
  bool hasLoaded = false;
  bool failed = false;
  bool _disposed = false;

  Future<void> load() async {
    try {
      final all = await _repository.getAll();
      upcoming = all.where((reminder) => reminder.isUpcoming).toList()
        ..sort((a, b) => a.nextAt.compareTo(b.nextAt));
      past = all.reversed.where((reminder) => !reminder.isUpcoming).toList();
      hasLoaded = true;
      failed = false;
    } catch (error) {
      debugPrint('could not load the reminders: $error');
      failed = true;
    }
    notificationsEnabled = await _notifications.areEnabled();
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

  Future<void> openNotificationSettings() => _notifications.openSettings();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
