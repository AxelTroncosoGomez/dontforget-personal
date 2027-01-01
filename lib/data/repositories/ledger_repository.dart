import 'package:sqflite/sqflite.dart';

import '../../domain/models/ledger.dart';
import '../../domain/models/month.dart';
import '../../domain/models/receipt.dart';
import '../services/app_database.dart';
import 'bills_repository.dart';

class LedgerRepository {
  LedgerRepository(this._database);

  final AppDatabase _database;

  /// Every income minus every expense and paid bill, across all months.
  Future<int> balance() async {
    final db = await _database.open();
    final rows = await db.rawQuery('''
      SELECT
        (SELECT COALESCE(SUM(amount), 0) FROM ${AppDatabase.incomesTable})
        - (SELECT COALESCE(SUM(cost), 0) FROM ${AppDatabase.expenseItemsTable})
        - (SELECT COALESCE(SUM(amount), 0)
           FROM ${AppDatabase.billPaymentsTable} WHERE paid = 1)
        AS balance
    ''');
    return rows.single['balance']! as int;
  }

  Future<Map<Month, int>> monthlyIncome() async {
    final db = await _database.open();
    final rows = await db.rawQuery('''
      SELECT substr(date, 1, 7) AS month, SUM(amount) AS total
      FROM ${AppDatabase.incomesTable} GROUP BY 1
    ''');
    return {
      for (final row in rows)
        Month.parse(row['month']! as String): row['total']! as int,
    };
  }

  /// Movements dated within [month], newest first.
  Future<List<LedgerEntry>> getMonth(Month month) async {
    final db = await _database.open();
    final range = ['${month.key}-01', '${month.next.key}-01'];
    final incomes = await db.query(
      AppDatabase.incomesTable,
      where: 'date >= ? AND date < ?',
      whereArgs: range,
      orderBy: 'id DESC',
    );
    final expenses = await db.query(
      AppDatabase.expensesTable,
      where: 'date >= ? AND date < ?',
      whereArgs: range,
      orderBy: 'id DESC',
    );
    final items = await db.rawQuery('''
      SELECT i.expense_id, i.name, i.cost
      FROM ${AppDatabase.expenseItemsTable} i
      JOIN ${AppDatabase.expensesTable} e ON e.id = i.expense_id
      WHERE e.date >= ? AND e.date < ?
      ORDER BY i.id
      ''', range);
    final payments = await db.rawQuery('''
      SELECT b.*, p.month, p.paid, p.amount, p.paid_on,
             p.receipt_file, p.receipt_name
      FROM ${AppDatabase.billPaymentsTable} p
      JOIN ${AppDatabase.billsTable} b ON b.id = p.bill_id
      WHERE p.paid = 1 AND p.paid_on >= ? AND p.paid_on < ?
      ORDER BY b.id
      ''', range);

    final itemsByExpense = <int, List<ExpenseItem>>{};
    for (final row in items) {
      itemsByExpense
          .putIfAbsent(row['expense_id']! as int, () => [])
          .add(
            ExpenseItem(
              name: row['name']! as String,
              cost: row['cost']! as int,
            ),
          );
    }
    final entries = <LedgerEntry>[
      for (final row in incomes)
        Income(
          id: row['id']! as int,
          amount: row['amount']! as int,
          date: DateTime.parse(row['date']! as String),
          receipt: Receipt.fromRow(row),
        ),
      for (final row in expenses)
        Expense(
          id: row['id']! as int,
          category: ExpenseCategory.fromKey(row['category']! as String),
          place: row['place'] as String?,
          date: DateTime.parse(row['date']! as String),
          items: itemsByExpense[row['id']] ?? const [],
          receipt: Receipt.fromRow(row),
        ),
      for (final row in payments)
        BillPayment(
          BillsRepository.billFromRow(
            row,
            Month.parse(row['month']! as String),
          ),
        ),
    ];
    // List.sort is not stable, so the original position breaks ties.
    final indexed = entries.indexed.toList()
      ..sort((a, b) {
        final byDate = b.$2.date.compareTo(a.$2.date);
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
      });
    return [for (final (_, entry) in indexed) entry];
  }

  Future<void> saveIncome(Income income) async {
    final db = await _database.open();
    final values = {
      'amount': income.amount,
      'date': dayKey(income.date),
      ...Receipt.toRow(income.receipt),
    };
    if (income.id == null) {
      await db.insert(AppDatabase.incomesTable, values);
    } else {
      await db.update(
        AppDatabase.incomesTable,
        values,
        where: 'id = ?',
        whereArgs: [income.id],
      );
    }
  }

  Future<void> deleteIncome(int id) async {
    final db = await _database.open();
    await db.delete(AppDatabase.incomesTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> saveExpense(Expense expense) async {
    final db = await _database.open();
    final values = {
      'category': expense.category.key,
      'place': expense.place,
      'date': dayKey(expense.date),
      ...Receipt.toRow(expense.receipt),
    };
    await db.transaction((txn) async {
      var id = expense.id;
      if (id == null) {
        id = await txn.insert(AppDatabase.expensesTable, values);
      } else {
        await txn.update(
          AppDatabase.expensesTable,
          values,
          where: 'id = ?',
          whereArgs: [id],
        );
        await _deleteItems(txn, id);
      }
      for (final item in expense.items) {
        await txn.insert(AppDatabase.expenseItemsTable, {
          'expense_id': id,
          'name': item.name,
          'cost': item.cost,
        });
      }
    });
  }

  Future<void> deleteExpense(int id) async {
    final db = await _database.open();
    await db.transaction((txn) async {
      await _deleteItems(txn, id);
      await txn.delete(
        AppDatabase.expensesTable,
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  Future<List<String>> getPlaces(ExpenseCategory category) async {
    final db = await _database.open();
    final rows = await db.query(
      AppDatabase.placesTable,
      where: 'category = ?',
      whereArgs: [category.key],
      orderBy: 'id',
    );
    return [for (final row in rows) row['name']! as String];
  }

  /// Returns the stored name, which may differ in case from [name].
  Future<String> addPlace(ExpenseCategory category, String name) async {
    final db = await _database.open();
    await db.insert(AppDatabase.placesTable, {
      'category': category.key,
      'name': name.trim(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final rows = await db.query(
      AppDatabase.placesTable,
      where: 'category = ? AND name = ?',
      whereArgs: [category.key, name.trim()],
    );
    return rows.single['name']! as String;
  }

  Future<void> _deleteItems(DatabaseExecutor db, int expenseId) {
    return db.delete(
      AppDatabase.expenseItemsTable,
      where: 'expense_id = ?',
      whereArgs: [expenseId],
    );
  }
}
