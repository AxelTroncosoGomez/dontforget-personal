import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether the phone lets reminders go out while the app is closed.
class BackgroundAccess {
  const BackgroundAccess({
    this.needsAutostart = false,
    this.batteryUnrestricted = true,
    this.late = false,
  });

  /// The phone has its own switch, and it does not tell if it is on.
  final bool needsAutostart;
  final bool batteryUnrestricted;

  /// A reminder only went out when the user opened the app.
  final bool late;
}

class NotificationService {
  static const _channel = MethodChannel('dontforget/notifications');

  void listen(VoidCallback? onChanged) {
    _channel.setMethodCallHandler(
      onChanged == null ? null : (_) async => onChanged(),
    );
  }

  /// Call after changing reminders, bills or their settings.
  Future<void> sync() => _run('sync');
  Future<void> request() => _run('request');
  Future<void> openSettings() => _run('openSettings');

  Future<bool> areEnabled() async => await _run<bool>('areEnabled') ?? true;

  /// Section to show when the app was opened from a notification or the bubble.
  Future<String?> takeOpenRequest() => _run<String>('takeOpenRequest');

  Future<BackgroundAccess> background() async {
    final raw = await _run<Map<Object?, Object?>>('background') ?? const {};
    return BackgroundAccess(
      needsAutostart: raw['needsAutostart'] == true,
      batteryUnrestricted: raw['batteryUnrestricted'] != false,
      late: raw['late'] == true,
    );
  }

  Future<void> openAutostart() => _run('openAutostart');
  Future<void> requestBattery() => _run('requestBattery');
  Future<void> openAppDetails() => _run('openAppDetails');
  Future<void> clearLate() => _run('clearLate');

  // The data is already saved, so a failure here must not undo it.
  Future<T?> _run<T>(String method) async {
    try {
      return await _channel.invokeMethod<T>(method);
    } catch (error) {
      debugPrint('notifications: $method failed: $error');
      return null;
    }
  }
}
