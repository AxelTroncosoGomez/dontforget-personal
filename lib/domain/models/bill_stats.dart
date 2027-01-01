import 'bill.dart';
import 'month.dart';

/// One paid bill in one month.
class BillRecord {
  const BillRecord({
    required this.name,
    required this.kind,
    required this.month,
    required this.amount,
  });

  final String name;
  final BillKind kind;
  final Month month;
  final int amount;
}

/// Null means the month has no records, which is not the same as zero.
typedef MonthPoint = ({Month month, int? amount});

/// How much of a month's income went to bills.
class BillImpact {
  const BillImpact({
    required this.month,
    required this.income,
    required this.byKind,
  });

  final Month month;
  final int income;
  final Map<BillKind, int> byKind;

  int get total => byKind.values.fold(0, (sum, amount) => sum + amount);

  int percentOf(int amount) => (amount * 100 / income).round();
}

class BillChange {
  const BillChange({
    required this.name,
    required this.month,
    required this.amount,
    required this.monthBefore,
    required this.yearBefore,
  });

  final String name;
  final Month month;
  final int amount;
  final int? monthBefore;
  final int? yearBefore;

  /// The yearly change says more, so it wins when both exist.
  double? get growth {
    final base = yearBefore ?? monthBefore;
    return base == null || base == 0 ? null : (amount - base) / base;
  }
}

class BillStats {
  BillStats({
    required List<BillRecord> records,
    required this.incomes,
    required this.current,
  }) : records = [
         for (final record in records)
           if (!(current < record.month)) record,
       ];

  final List<BillRecord> records;
  final Map<Month, int> incomes;
  final Month current;

  Map<Month, int> totals({BillKind? kind, String? name}) {
    final totals = <Month, int>{};
    for (final record in records) {
      if ((kind == null || record.kind == kind) &&
          (name == null || record.name == name)) {
        totals.update(
          record.month,
          (sum) => sum + record.amount,
          ifAbsent: () => record.amount,
        );
      }
    }
    return totals;
  }

  /// Every month from the first record on, at most [months] back.
  List<MonthPoint> series({BillKind? kind, String? name, int? months}) {
    final amounts = totals(kind: kind, name: name);
    if (amounts.isEmpty) {
      return const [];
    }
    final first = amounts.keys.reduce((a, b) => a < b ? a : b);
    final points = <MonthPoint>[];
    for (
      var month = current;
      !(month < first) && (months == null || points.length < months);
      month = month.previous
    ) {
      points.add((month: month, amount: amounts[month]));
    }
    if (points.first.amount == null) {
      points.removeAt(0);
    }
    return points.reversed.toList();
  }

  /// Latest month with both income and paid bills.
  BillImpact? get impact {
    final paid = totals();
    final months = paid.keys.where((month) => (incomes[month] ?? 0) > 0);
    if (months.isEmpty) {
      return null;
    }
    final month = months.reduce((a, b) => a < b ? b : a);
    return BillImpact(
      month: month,
      income: incomes[month]!,
      byKind: {
        for (final kind in BillKind.values)
          kind: totals(kind: kind)[month] ?? 0,
      },
    );
  }

  /// Latest payment of each bill against earlier ones, biggest rise first.
  List<BillChange> get changes {
    final changes = <BillChange>[];
    for (final name in {for (final record in records) record.name}) {
      final amounts = totals(name: name);
      final month = amounts.keys.reduce((a, b) => a < b ? b : a);
      changes.add(
        BillChange(
          name: name,
          month: month,
          amount: amounts[month]!,
          monthBefore: amounts[month.previous],
          yearBefore: amounts[Month(month.year - 1, month.month)],
        ),
      );
    }
    return changes..sort(
      (a, b) => (b.growth ?? double.negativeInfinity).compareTo(
        a.growth ?? double.negativeInfinity,
      ),
    );
  }
}
