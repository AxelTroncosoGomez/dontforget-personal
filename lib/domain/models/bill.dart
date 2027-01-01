import 'month.dart';
import 'receipt.dart';

/// scheduled and toConfirm are for subscriptions, which charge themselves.
enum BillStatus { paid, pending, overdue, untracked, scheduled, toConfirm }

enum BillKind {
  account('Cuenta', 'Cuentas'),
  subscription('Suscripcion', 'Suscripciones');

  const BillKind(this.label, this.plural);

  final String label;
  final String plural;
}

enum PayMethod {
  credit('Credito'),
  debit('Debito');

  const PayMethod(this.label);

  final String label;
}

/// What the user configures once for a bill, for every month.
class BillSetup {
  const BillSetup({
    required this.name,
    this.kind = BillKind.account,
    this.payUrl,
    this.clientNumber,
    this.usesBank = false,
    this.method,
    this.chargeDay = 1,
  });

  factory BillSetup.fromRow(Map<String, Object?> row) {
    final url = row['pay_url'] as String?;
    final method = row['method'] as String?;
    return BillSetup(
      name: row['name']! as String,
      kind: BillKind.values.byName(row['kind']! as String),
      payUrl: url == null ? null : Uri.parse(url),
      clientNumber: row['client_number'] as String?,
      usesBank: row['uses_bank'] == 1,
      method: method == null ? null : PayMethod.values.byName(method),
      chargeDay: row['charge_day']! as int,
    );
  }

  final String name;
  final BillKind kind;

  /// Site where it is paid.
  final Uri? payUrl;
  final String? clientNumber;

  /// Paid with a bank transfer.
  final bool usesBank;
  final PayMethod? method;
  final int chargeDay;

  bool get isSubscription => kind == BillKind.subscription;

  Map<String, Object?> toRow() => {
    'name': name.trim(),
    'kind': kind.name,
    'pay_url': payUrl?.toString(),
    'client_number': clientNumber,
    'uses_bank': usesBank ? 1 : 0,
    'method': method?.name,
    'charge_day': chargeDay,
  };
}

class Bill {
  const Bill({
    required this.id,
    required this.setup,
    required this.month,
    required this.since,
    this.paid = false,
    this.amount,
    this.paidOn,
    this.receipt,
    this.lastAmount,
  });

  final int id;
  final BillSetup setup;
  final Month month;

  /// First month in which this bill has to be paid.
  final Month since;
  final bool paid;
  final int? amount;
  final DateTime? paidOn;
  final Receipt? receipt;

  /// Paid the last time before [month].
  final int? lastAmount;

  String get name => setup.name;

  /// Accounts are paid on the last day of the month or the first of the next
  /// one. Subscriptions are charged within their month.
  DateTime get dueDate {
    if (!setup.isSubscription) {
      return month.next.firstDay;
    }
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    return DateTime(
      month.year,
      month.month,
      setup.chargeDay > lastDay ? lastDay : setup.chargeDay,
    );
  }

  BillStatus statusOn(DateTime today) {
    if (paid) {
      return BillStatus.paid;
    }
    if (month < since) {
      return BillStatus.untracked;
    }
    final day = dayOf(today);
    if (setup.isSubscription) {
      return day.isBefore(dueDate)
          ? BillStatus.scheduled
          : BillStatus.toConfirm;
    }
    return day.isAfter(dueDate) ? BillStatus.overdue : BillStatus.pending;
  }

  Bill withSetup(BillSetup setup) => Bill(
    id: id,
    setup: setup,
    month: month,
    since: since,
    paid: paid,
    amount: amount,
    paidOn: paidOn,
    receipt: receipt,
    lastAmount: lastAmount,
  );

  Bill copyWith({
    required bool paid,
    required int? amount,
    required DateTime? paidOn,
    required Receipt? receipt,
  }) {
    return Bill(
      id: id,
      setup: setup,
      month: month,
      since: since,
      paid: paid,
      amount: amount,
      paidOn: paidOn,
      receipt: receipt,
      lastAmount: lastAmount,
    );
  }
}
