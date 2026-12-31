import 'month.dart';
import 'receipt.dart';

enum BillStatus { paid, pending, overdue, untracked }

class Bill {
  const Bill({
    required this.id,
    required this.name,
    required this.month,
    required this.since,
    this.paid = false,
    this.amount,
    this.paidOn,
    this.receipt,
  });

  final int id;
  final String name;
  final Month month;

  /// First month in which this bill has to be paid.
  final Month since;
  final bool paid;
  final int? amount;
  final DateTime? paidOn;
  final Receipt? receipt;

  /// Bills are paid on the last day of the month or the first of the next one.
  DateTime get dueDate => month.next.firstDay;

  BillStatus statusOn(DateTime today) {
    if (paid) {
      return BillStatus.paid;
    }
    if (month < since) {
      return BillStatus.untracked;
    }
    return dayOf(today).isAfter(dueDate)
        ? BillStatus.overdue
        : BillStatus.pending;
  }

  Bill copyWith({
    required bool paid,
    required int? amount,
    required DateTime? paidOn,
    required Receipt? receipt,
  }) {
    return Bill(
      id: id,
      name: name,
      month: month,
      since: since,
      paid: paid,
      amount: amount,
      paidOn: paidOn,
      receipt: receipt,
    );
  }
}
