import 'package:dont4get/data/repositories/bills_repository.dart';
import 'package:dont4get/data/repositories/ledger_repository.dart';
import 'package:dont4get/data/repositories/todo_repository.dart';
import 'package:dont4get/data/services/app_database.dart';
import 'package:dont4get/domain/models/bill.dart';
import 'package:dont4get/domain/models/ledger.dart';
import 'package:dont4get/domain/models/month.dart';
import 'package:dont4get/domain/models/receipt.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  const december = Month(2026, 12);
  const january = Month(2027, 1);
  late Directory directory;
  late String path;
  late AppDatabase database;
  late BillsRepository bills;
  late LedgerRepository ledger;

  AppDatabase openAt(DateTime now) =>
      AppDatabase(factory: databaseFactoryFfi, path: path, now: now);

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('d4g_finance_test_');
    path = p.join(directory.path, 'test.db');
    database = openAt(DateTime(2026, 12, 31));
    bills = BillsRepository(database);
    ledger = LedgerRepository(database);
  });

  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  Expense bakery(DateTime date) => Expense(
    category: ExpenseCategory.shop,
    place: 'Rincon Pan',
    date: date,
    items: const [
      ExpenseItem(name: 'Pan', cost: 1200),
      ExpenseItem(name: 'Queso', cost: 2000),
      ExpenseItem(name: 'Jamon', cost: 2000),
    ],
  );

  test('la actualizacion conserva los TODO de la version anterior', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE todos (id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'title TEXT NOT NULL, completed INTEGER NOT NULL DEFAULT 0, '
          'created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
        ),
      ),
    );
    await old.insert('todos', {
      'title': 'Comprar pan',
      'created_at': 1,
      'updated_at': 1,
    });
    await old.close();

    final todos = await TodoRepository(database).getAll();
    expect(todos.single.title, 'Comprar pan');
    expect(await bills.getMonth(december), hasLength(6));
  });

  test('el seguimiento parte el mes anterior si es dia 1', () async {
    expect(await bills.trackedSince(), december);
    await database.close();
    await databaseFactoryFfi.deleteDatabase(path);
    database = openAt(DateTime(2027, 1, 1));
    expect(await BillsRepository(database).trackedSince(), december);
  });

  test('el pago atrasa recien el dia 2 del mes siguiente', () async {
    final bill = (await bills.getMonth(december)).first;
    BillStatus on(DateTime day) => bill.statusOn(day, trackedSince: december);
    expect(on(DateTime(2026, 12, 31)), BillStatus.pending);
    expect(on(DateTime(2027, 1, 1, 23, 59)), BillStatus.pending);
    expect(on(DateTime(2027, 1, 2)), BillStatus.overdue);
    expect(
      bill.statusOn(DateTime(2027, 1, 2), trackedSince: january),
      BillStatus.untracked,
    );
  });

  test('saldo suma ingresos y resta gastos y pagos del mes', () async {
    await ledger.saveIncome(
      Income(amount: 1700689, date: DateTime(2026, 12, 30)),
    );
    await ledger.saveExpense(bakery(DateTime(2026, 12, 31)));
    final rent = (await bills.getMonth(december)).first;
    final paid = rent.copyWith(
      paid: true,
      amount: 450000,
      paidOn: DateTime(2027, 1, 1),
      receipt: const Receipt(file: 'a.pdf', name: 'arriendo.pdf'),
    );
    await bills.save(paid);
    expect(await ledger.balance(), 1700689 - 5200 - 450000);

    final decemberEntries = await ledger.getMonth(december);
    expect(decemberEntries.map((e) => e.title), ['Rincon Pan', 'Ingreso']);
    final payment = (await ledger.getMonth(january)).single as BillPayment;
    expect(payment.bill.month, december);
    expect(payment.bill.receipt?.name, 'arriendo.pdf');

    await bills.save(
      paid.copyWith(paid: false, amount: 450000, paidOn: null, receipt: null),
    );
    expect(await ledger.balance(), 1700689 - 5200);
    expect(await ledger.getMonth(january), isEmpty);
    expect(await bills.getUnpaidBefore(january), hasLength(6));
  });

  test('editar y eliminar un gasto actualiza el saldo', () async {
    await ledger.saveExpense(bakery(DateTime(2026, 12, 31)));
    final saved = (await ledger.getMonth(december)).single as Expense;
    await ledger.saveExpense(
      Expense(
        id: saved.id,
        category: ExpenseCategory.online,
        place: null,
        date: DateTime(2026, 12, 1),
        items: const [ExpenseItem(name: 'Libro', cost: 9990)],
      ),
    );
    final edited = (await ledger.getMonth(december)).single as Expense;
    expect(edited.title, 'Online');
    expect(edited.items.single.name, 'Libro');
    expect(await ledger.balance(), -9990);
    await ledger.deleteExpense(edited.id!);
    expect(await ledger.balance(), 0);
  });

  test('lugares por categoria sin duplicados', () async {
    expect(await ledger.getPlaces(ExpenseCategory.supermarket), [
      'Lider',
      'Santa Isabel',
      'Jumbo',
      'Tottus',
      'Distribuidora',
    ]);
    expect(
      await ledger.addPlace(ExpenseCategory.shop, 'tiendita '),
      'Tiendita',
    );
    await ledger.addPlace(ExpenseCategory.shop, 'Don Luis');
    expect(await ledger.getPlaces(ExpenseCategory.shop), [
      'Rincon Pan',
      'Tiendita',
      'Don Luis',
    ]);
  });
}
