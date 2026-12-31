enum ClockStatus {
  idle,
  running,
  paused,
  ringing;

  static ClockStatus fromWire(Object? value) => values.firstWhere(
    (status) => status.name.toUpperCase() == value,
    orElse: () => idle,
  );
}

class ClockSnapshot {
  const ClockSnapshot({
    this.timerStatus = ClockStatus.idle,
    this.timerTotal = Duration.zero,
    this.timerRemaining = Duration.zero,
    this.stopwatchStatus = ClockStatus.idle,
    this.stopwatchElapsed = Duration.zero,
    this.canShowBubble = true,
  });

  final ClockStatus timerStatus;
  final Duration timerTotal;
  final Duration timerRemaining;
  final ClockStatus stopwatchStatus;
  final Duration stopwatchElapsed;
  final bool canShowBubble;

  bool get isRunning =>
      timerStatus == ClockStatus.running ||
      stopwatchStatus == ClockStatus.running;

  factory ClockSnapshot.fromMap(Map<String, Object?> map) {
    Duration millis(String key) =>
        Duration(milliseconds: (map[key] as num?)?.toInt() ?? 0);
    return ClockSnapshot(
      timerStatus: ClockStatus.fromWire(map['timerStatus']),
      timerTotal: millis('timerTotal'),
      timerRemaining: millis('timerRemaining'),
      stopwatchStatus: ClockStatus.fromWire(map['stopwatchStatus']),
      stopwatchElapsed: millis('stopwatchElapsed'),
      canShowBubble: map['canShowBubble'] as bool? ?? true,
    );
  }
}
