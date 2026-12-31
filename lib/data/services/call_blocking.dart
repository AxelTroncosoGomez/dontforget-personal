import 'package:flutter/services.dart';

import '../../domain/models/block_rule.dart';
import '../../domain/models/call_record.dart';

class CallBlocking {
  CallBlocking({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('dontforget/call_blocking');

  final MethodChannel _channel;

  Future<bool> isRoleHeld() async {
    final held = await _channel.invokeMethod<bool>('isRoleHeld');
    return held ?? false;
  }

  Future<void> requestRole() async {
    await _channel.invokeMethod<void>('requestRole');
  }

  Future<List<BlockRule>> getRules() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('getRules');
    return (raw ?? const [])
        .whereType<Map>()
        .map((item) => BlockRule.fromMap(item))
        .toList();
  }

  Future<void> saveRules(List<BlockRule> rules) async {
    await _channel.invokeMethod<void>(
      'saveRules',
      rules.map((rule) => rule.toMap()).toList(),
    );
  }

  Future<List<CallRecord>> getHistory() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('getHistory');
    return (raw ?? const [])
        .whereType<Map>()
        .map((item) => CallRecord.fromMap(item))
        .toList();
  }

  Future<TestNumberResult> testNumber(String number) async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'testNumber',
      number,
    );
    if (raw == null) {
      return const TestNumberResult(
        blocked: false,
        matchedType: null,
        matchedPattern: null,
      );
    }
    return TestNumberResult.fromMap(raw);
  }
}
