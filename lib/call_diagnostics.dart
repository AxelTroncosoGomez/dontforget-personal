import 'block_rule.dart';

class LastCallInfo {
  const LastCallInfo({
    required this.callCount,
    required this.timestamp,
    required this.rawHandle,
    required this.normalized,
    required this.ruleCount,
    required this.blocked,
    required this.matchedType,
    required this.matchedPattern,
    required this.error,
  });

  final int callCount;
  final DateTime timestamp;
  final String? rawHandle;
  final String normalized;
  final int ruleCount;
  final bool blocked;
  final RuleType? matchedType;
  final String? matchedPattern;
  final String? error;

  factory LastCallInfo.fromMap(Map<Object?, Object?> map) {
    final millis = (map['timestamp'] as num?)?.toInt() ?? 0;
    final rawType = map['matchedType'] as String?;
    return LastCallInfo(
      callCount: (map['callCount'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.fromMillisecondsSinceEpoch(millis),
      rawHandle: map['rawHandle'] as String?,
      normalized: map['normalized'] as String? ?? '',
      ruleCount: (map['ruleCount'] as num?)?.toInt() ?? 0,
      blocked: map['blocked'] as bool? ?? false,
      matchedType: rawType == null ? null : RuleType.fromWire(rawType),
      matchedPattern: map['matchedPattern'] as String?,
      error: map['error'] as String?,
    );
  }
}

class TestNumberResult {
  const TestNumberResult({
    required this.blocked,
    required this.matchedType,
    required this.matchedPattern,
  });

  final bool blocked;
  final RuleType? matchedType;
  final String? matchedPattern;

  factory TestNumberResult.fromMap(Map<Object?, Object?> map) {
    final rawType = map['matchedType'] as String?;
    return TestNumberResult(
      blocked: map['blocked'] as bool? ?? false,
      matchedType: rawType == null ? null : RuleType.fromWire(rawType),
      matchedPattern: map['matchedPattern'] as String?,
    );
  }
}
