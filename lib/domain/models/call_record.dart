import 'block_rule.dart';

class CallRecord {
  const CallRecord({
    required this.timestamp,
    required this.number,
    required this.blocked,
    required this.matchedPattern,
    required this.failed,
  });

  final DateTime timestamp;
  final String? number;
  final bool blocked;
  final String? matchedPattern;
  final bool failed;

  factory CallRecord.fromMap(Map<Object?, Object?> map) {
    return CallRecord(
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestamp'] as num?)?.toInt() ?? 0,
      ),
      number: map['rawHandle'] as String?,
      blocked: map['blocked'] as bool? ?? false,
      matchedPattern: map['matchedPattern'] as String?,
      failed: map['failed'] as bool? ?? false,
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
