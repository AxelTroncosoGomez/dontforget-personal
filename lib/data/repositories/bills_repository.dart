import 'package:sqflite/sqflite.dart';

import '../../domain/models/bill.dart';
import '../../domain/models/month.dart';
import '../../domain/models/receipt.dart';
import '../services/app_database.dart';

class BillsRepository {
  BillsRepository(this._database);

  final AppDatabase _database;

  /// Active bills, plus removed ones that were paid in [month].
  Future<List<Bill>> getMonth(Month month) async {
    final db = await _database.open();
    final rows = await db.rawQuery(
      '''
      SELECT b.id, b.name, b.since, p.paid, p.amount, p.paid_on,
             p.receipt_file, p.receipt_name
      FROM ${AppDatabase.billsTable} b
      LEFT JOIN ${AppDatabase.billPaymentsTable} p
        ON p.bill_id = b.id AND p.month = ?
      WHERE b.active = 1 OR p.paid = 1
      ORDER BY b.id
      ''',
      [month.key],
    );
    return rows.map((row) => billFromRow(row, month)).toList();
  }

  /// Unpaid bills of the months before [month], oldest first.
  Future<List<Bill>> getUnpaidBefore(Month month) async {
    final db = await _database.open();
    final rows = await db.rawQuery(
      'SELECT MIN(since) AS since FROM ${AppDatabase.billsTable} '
      'WHERE active = 1',
    );
    final first = rows.single['since'] as String?;
    if (first == null) {
      return const [];
    }
    final unpaid = <Bill>[];
    for (var m = Month.parse(first); m < month; m = m.next) {
      final bills = await getMonth(m);
      unpaid.addAll(bills.where((bill) => !bill.paid && !(m < bill.since)));
    }
    return unpaid;
  }

  /// Adds a bill, or brings back a removed one with the same name.
  /// Returns false when an active bill already uses the name.
  Future<bool> add(String name, Month since) async {
    final db = await _database.open();
    final existing = await _findByName(name);
    if (existing == null) {
      await db.insert(AppDatabase.billsTable, {
        'name': name.trim(),
        'since': since.key,
      });
      return true;
    }
    if (existing['active'] == 1) {
      return false;
    }
    await db.update(
      AppDatabase.billsTable,
      {'active': 1, 'since': since.key},
      where: 'id = ?',
      whereArgs: [existing['id']],
    );
    return true;
  }

  /// Returns false when another bill already uses the name.
  Future<bool> rename(int id, String name) async {
    final existing = await _findByName(name);
    if (existing != null && existing['id'] != id) {
      return false;
    }
    final db = await _database.open();
    await db.update(
      AppDatabase.billsTable,
      {'name': name.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
    return true;
  }

  /// Stops asking for the bill. Its payments stay in the ledger.
  Future<void> remove(int id) async {
    final db = await _database.open();
    await db.update(
      AppDatabase.billsTable,
      {'active': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Map<String, Object?>?> _findByName(String name) async {
    final db = await _database.open();
    final rows = await db.query(
      AppDatabase.billsTable,
      where: 'name = ? COLLATE NOCASE',
      whereArgs: [name.trim()],
    );
    return rows.firstOrNull;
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
      since: Month.parse(row['since']! as String),
      paid: row['paid'] == 1,
      amount: row['amount'] as int?,
      paidOn: paidOn == null ? null : DateTime.parse(paidOn),
      receipt: Receipt.fromRow(row),
    );
  }
}
