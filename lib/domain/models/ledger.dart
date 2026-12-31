import 'bill.dart';
import 'receipt.dart';

enum ExpenseCategory {
  supermarket('super', 'Super', placeLabel: 'Supermercado'),
  shop('negocio', 'Negocio', placeLabel: 'Negocio'),
  restaurant('restorant', 'Restorant'),
  online('online', 'Online');

  const ExpenseCategory(this.key, this.label, {this.placeLabel});

  final String key;
  final String label;

  /// Label of the second dropdown, or null when the category has none.
  final String? placeLabel;

  bool get hasPlaces => placeLabel != null;

  static ExpenseCategory fromKey(String key) =>
      values.firstWhere((category) => category.key == key);
}

class ExpenseItem {
  const ExpenseItem({required this.name, required this.cost});

  final String name;
  final int cost;
}

sealed class LedgerEntry {
  const LedgerEntry();

  DateTime get date;
  String get title;
  Receipt? get receipt;

  /// Signed effect on the balance.
  int get delta;
}

class Income extends LedgerEntry {
  const Income({
    this.id,
    required this.amount,
    required this.date,
    this.receipt,
  });

  final int? id;
  final int amount;
  @override
  final DateTime date;
  @override
  final Receipt? receipt;

  @override
  String get title => 'Ingreso';
  @override
  int get delta => amount;
}

class Expense extends LedgerEntry {
  const Expense({
    this.id,
    required this.category,
    required this.place,
    required this.date,
    required this.items,
    this.receipt,
  });

  final int? id;
  final ExpenseCategory category;
  final String? place;
  @override
  final DateTime date;
  final List<ExpenseItem> items;
  @override
  final Receipt? receipt;

  int get total => items.fold(0, (sum, item) => sum + item.cost);

  @override
  String get title => place ?? category.label;
  @override
  int get delta => -total;
}

class BillPayment extends LedgerEntry {
  const BillPayment(this.bill);

  final Bill bill;

  @override
  DateTime get date => bill.paidOn!;
  @override
  String get title => bill.name;
  @override
  Receipt? get receipt => bill.receipt;
  @override
  int get delta => -(bill.amount ?? 0);
}
