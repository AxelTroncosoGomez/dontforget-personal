import 'package:flutter/foundation.dart';

import '../../../data/repositories/ledger_repository.dart';
import '../../../domain/models/ledger.dart';
import '../../../domain/models/month.dart';

class LedgerViewModel extends ChangeNotifier {
  LedgerViewModel(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _month = Month.of(today);
  }

  final LedgerRepository _repository;
  final DateTime Function() _clock;

  late Month _month;
  int _request = 0;

  int balance = 0;
  List<LedgerEntry> entries = const [];
  bool hasLoaded = false;
  bool failed = false;

  DateTime get today => _clock();
  Month get month => _month;

  int get monthIncome => entries
      .where((entry) => entry.delta > 0)
      .fold(0, (sum, entry) => sum + entry.delta);

  int get monthSpent => entries
      .where((entry) => entry.delta < 0)
      .fold(0, (sum, entry) => sum - entry.delta);

  Future<void> showMonth(Month month) {
    _month = month;
    return load();
  }

  Future<void> load() async {
    final request = ++_request;
    try {
      final loadedBalance = await _repository.balance();
      final loaded = await _repository.getMonth(_month);
      if (request != _request) {
        return;
      }
      balance = loadedBalance;
      entries = loaded;
      hasLoaded = true;
      failed = false;
    } catch (error) {
      debugPrint('could not load the ledger: $error');
      if (request != _request) {
        return;
      }
      failed = true;
    }
    notifyListeners();
  }

  Future<void> saveIncome(Income income) async {
    await _repository.saveIncome(income);
    await showMonth(Month.of(income.date));
  }

  Future<void> saveExpense(Expense expense) async {
    await _repository.saveExpense(expense);
    await showMonth(Month.of(expense.date));
  }

  Future<void> deleteIncome(Income income) async {
    await _repository.deleteIncome(income.id!);
    await load();
  }

  Future<void> deleteExpense(Expense expense) async {
    await _repository.deleteExpense(expense.id!);
    await load();
  }

  Future<List<String>> getPlaces(ExpenseCategory category) =>
      _repository.getPlaces(category);

  Future<String> addPlace(ExpenseCategory category, String name) =>
      _repository.addPlace(category, name);
}
