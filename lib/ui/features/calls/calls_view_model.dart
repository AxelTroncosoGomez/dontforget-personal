import 'package:flutter/foundation.dart';

import '../../../data/services/call_blocking.dart';
import '../../../domain/models/block_rule.dart';
import '../../../domain/models/call_record.dart';

class CallsViewModel extends ChangeNotifier {
  CallsViewModel(this._service);

  final CallBlocking _service;

  bool active = false;
  bool hasLoaded = false;
  List<BlockRule> rules = const [];
  List<CallRecord> history = const [];

  Future<void> load() async {
    active = await _read(_service.isRoleHeld, false);
    rules = await _read(_service.getRules, rules);
    history = await _read(_service.getHistory, history);
    hasLoaded = true;
    notifyListeners();
  }

  Future<void> activate() async {
    await _service.requestRole();
    await load();
  }

  /// Applies the change at once and restores the old rules if saving fails.
  Future<void> saveRules(List<BlockRule> updated) async {
    final previous = rules;
    rules = updated;
    notifyListeners();
    try {
      await _service.saveRules(updated);
    } catch (_) {
      rules = previous;
      notifyListeners();
      rethrow;
    }
  }

  Future<TestNumberResult> testNumber(String number) =>
      _service.testNumber(number);

  Future<T> _read<T>(Future<T> Function() action, T fallback) async {
    try {
      return await action();
    } catch (error) {
      debugPrint('could not read the call blocking state: $error');
      return fallback;
    }
  }
}
