import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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
