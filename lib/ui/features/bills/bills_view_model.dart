import 'package:flutter/foundation.dart';

import '../../../data/repositories/bills_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../../domain/models/bill.dart';
import '../../../domain/models/month.dart';

class BillsViewModel extends ChangeNotifier {
  BillsViewModel(
    this._repository,
    this._notifications, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _month = Month.of(today);
  }

  final BillsRepository _repository;
  final NotificationService _notifications;
  final DateTime Function() _clock;

  late Month _month;
  int _request = 0;

  List<Bill> bills = const [];

  /// Unpaid bills of months before the current one.
  List<Bill> earlierUnpaid = const [];
  bool hasLoaded = false;
  bool failed = false;

  DateTime get today => _clock();
  Month get month => _month;

  BillStatus statusOf(Bill bill) => bill.statusOn(today);

  int get paidCount => bills.where((bill) => bill.paid).length;

  int get paidTotal => bills
      .where((bill) => bill.paid)
      .fold(0, (sum, bill) => sum + (bill.amount ?? 0));

  Future<void> showMonth(Month month) {
    _month = month;
    return load();
  }

  Future<void> load() async {
    final request = ++_request;
    try {
      final month = _month;
      final loaded = await _repository.getMonth(month);
      final earlier = await _repository.getUnpaidBefore(Month.of(today));
      if (request != _request) {
        return;
      }
      bills = loaded;
      earlierUnpaid = earlier;
      hasLoaded = true;
      failed = false;
    } catch (error) {
      debugPrint('could not load the bills: $error');
      if (request != _request) {
        return;
      }
      failed = true;
    }
    notifyListeners();
  }

  Future<void> save(Bill bill) async {
    await _repository.save(bill);
    await _refresh();
  }

  Future<bool> add(String name) async {
    final added = await _repository.add(name, Month.of(today));
    await _refresh();
    return added;
  }

  Future<bool> rename(Bill bill, String name) async {
    final renamed = await _repository.rename(bill.id, name);
    await _refresh();
    return renamed;
  }

  Future<void> remove(Bill bill) async {
    await _repository.remove(bill.id);
    await _refresh();
  }

  Future<void> _refresh() async {
    await _notifications.sync();
    await load();
  }
}
