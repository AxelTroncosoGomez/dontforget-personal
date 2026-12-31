import 'package:sqflite/sqflite.dart';

import '../../domain/models/bill.dart';
import '../../domain/models/month.dart';
import '../../domain/models/receipt.dart';
import '../services/app_database.dart';

class BillsRepository {
  BillsRepository(this._database);

  final AppDatabase _database;

  Future<Month> trackedSince() async {
    final db = await _database.open();
    final rows = await db.query(
      AppDatabase.settingsTable,
      where: 'key = ?',
      whereArgs: [AppDatabase.trackedSinceKey],
    );
    return Month.parse(rows.single['value']! as String);
  }

  Future<List<Bill>> getMonth(Month month) async {
    final db = await _database.open();
    final rows = await db.rawQuery(
      '''
      SELECT b.id, b.name, p.paid, p.amount, p.paid_on,
             p.receipt_file, p.receipt_name
      FROM ${AppDatabase.billsTable} b
      LEFT JOIN ${AppDatabase.billPaymentsTable} p
        ON p.bill_id = b.id AND p.month = ?
      ORDER BY b.id
      ''',
      [month.key],
    );
    return rows.map((row) => billFromRow(row, month)).toList();
  }

  /// Unpaid bills of tracked months before [month], oldest first.
  Future<List<Bill>> getUnpaidBefore(Month month) async {
    final unpaid = <Bill>[];
    for (var m = await trackedSince(); m < month; m = m.next) {
      unpaid.addAll((await getMonth(m)).where((bill) => !bill.paid));
    }
    return unpaid;
  }

  Future<void> save(Bill bill) async {
    final paidOn = bill.paidOn;
    final db = await _database.open();
    await db.insert(AppDatabase.billPaymentsTable, {
      'bill_id': bill.id,
      'month': bill.month.key,
      'paid': bill.paid ? 1 : 0,
      'amount': bill.amount,
      'paid_on': bill.paid && paidOn != null ? dayKey(paidOn) : null,
      ...Receipt.toRow(bill.receipt),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Bill billFromRow(Map<String, Object?> row, Month month) {
    final paidOn = row['paid_on'] as String?;
    return Bill(
      id: row['id']! as int,
      name: row['name']! as String,
      month: month,
      paid: row['paid'] == 1,
      amount: row['amount'] as int?,
      paidOn: paidOn == null ? null : DateTime.parse(paidOn),
      receipt: Receipt.fromRow(row),
    );
  }
}
