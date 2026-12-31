import 'package:flutter/services.dart';

import '../../domain/models/clock_snapshot.dart';

class ClockService {
  ClockService();

  static const _channel = MethodChannel('dontforget/clock');

  void listen(VoidCallback? onChanged) {
    _channel.setMethodCallHandler(
      onChanged == null ? null : (_) async => onChanged(),
    );
  }

  Future<ClockSnapshot> getState() => _snapshot('getState');
  Future<ClockSnapshot> startTimer(Duration total) =>
      _snapshot('startTimer', total.inMilliseconds);
  Future<ClockSnapshot> pauseTimer() => _snapshot('pauseTimer');
  Future<ClockSnapshot> resumeTimer() => _snapshot('resumeTimer');
  Future<ClockSnapshot> resetTimer() => _snapshot('resetTimer');
  Future<ClockSnapshot> startStopwatch() => _snapshot('startStopwatch');
  Future<ClockSnapshot> pauseStopwatch() => _snapshot('pauseStopwatch');
  Future<ClockSnapshot> resetStopwatch() => _snapshot('resetStopwatch');

  Future<void> requestNotifications() =>
      _channel.invokeMethod('requestNotifications');
  Future<void> requestBubble() => _channel.invokeMethod('requestBubble');

  Future<ClockSnapshot> _snapshot(String method, [Object? arguments]) async {
    final raw = await _channel.invokeMapMethod<String, Object?>(
      method,
      arguments,
    );
    return ClockSnapshot.fromMap(raw ?? const {});
  }
}
