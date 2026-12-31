import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/services/clock_service.dart';
import '../../../domain/models/clock_snapshot.dart';

/// Mirrors the phone-side clock and interpolates between its updates.
class ClockViewModel extends ChangeNotifier {
  ClockViewModel(this._service) {
    _service.listen(refresh);
  }

  final ClockService _service;
  final _sinceSnapshot = Stopwatch();

  ClockSnapshot _snapshot = const ClockSnapshot();
  bool failed = false;
  bool _disposed = false;

  ClockSnapshot get snapshot => _snapshot;

  Duration get timerRemaining {
    if (_snapshot.timerStatus != ClockStatus.running) {
      return _snapshot.timerRemaining;
    }
    final left = _snapshot.timerRemaining - _sinceSnapshot.elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  Duration get stopwatchElapsed =>
      _snapshot.stopwatchStatus == ClockStatus.running
      ? _snapshot.stopwatchElapsed + _sinceSnapshot.elapsed
      : _snapshot.stopwatchElapsed;

  Future<void> refresh() => _apply(_service.getState);

  Future<void> startTimer(Duration total) async {
    await _askNotifications();
    await _apply(() => _service.startTimer(total));
  }

  Future<void> pauseTimer() => _apply(_service.pauseTimer);
  Future<void> resumeTimer() => _apply(_service.resumeTimer);
  Future<void> resetTimer() => _apply(_service.resetTimer);

  Future<void> startStopwatch() async {
    await _askNotifications();
    await _apply(_service.startStopwatch);
  }

  Future<void> pauseStopwatch() => _apply(_service.pauseStopwatch);
  Future<void> resetStopwatch() => _apply(_service.resetStopwatch);

  Future<void> requestBubble() async {
    try {
      await _service.requestBubble();
    } catch (error) {
      debugPrint('could not open the bubble settings: $error');
    }
  }

  Future<bool> takeOpenRequest() async {
    try {
      return await _service.takeOpenRequest();
    } catch (_) {
      return false;
    }
  }

  Future<void> _askNotifications() async {
    try {
      await _service.requestNotifications();
    } catch (error) {
      debugPrint('could not ask for notifications: $error');
    }
  }

  Future<void> _apply(Future<ClockSnapshot> Function() action) async {
    try {
      final snapshot = await action();
      _snapshot = snapshot;
      _sinceSnapshot
        ..reset()
        ..start();
      failed = false;
    } catch (error) {
      debugPrint('clock action failed: $error');
      failed = true;
    }
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _service.listen(null);
    super.dispose();
  }
}
