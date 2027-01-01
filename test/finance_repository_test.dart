import 'dart:io';

import 'package:dont4get/data/repositories/bills_repository.dart';
import 'package:dont4get/data/repositories/ledger_repository.dart';
import 'package:dont4get/data/repositories/reminders_repository.dart';
import 'package:dont4get/data/repositories/todo_repository.dart';
import 'package:dont4get/data/services/app_database.dart';
import 'package:dont4get/domain/models/bill.dart';
import 'package:dont4get/domain/models/ledger.dart';
import 'package:dont4get/domain/models/month.dart';
import 'package:dont4get/domain/models/receipt.dart';
import 'package:dont4get/domain/models/reminder.dart';
import 'package:dont4get/domain/models/todo_item.dart';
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
    receipt: const Receipt(file: 'b.jpg', name: 'boleta.jpg'),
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
    expect(await bills.getMonth(december), hasLength(9));
  });

  test('la actualizacion desde 1.3.0 conserva todos los datos', () async {
    final old = await databaseFactoryFfi.openDatabase(path);
    final schema = await File('test/support/schema_v2.sql').readAsString();
    for (final statement in schema.split(';')) {
      if (statement.trim().isNotEmpty) {
        await old.execute(statement);
      }
    }
    await old.close();

    database = openAt(DateTime(2027, 1, 20));
    bills = BillsRepository(database);
    ledger = LedgerRepository(database);
    expect(await ledger.balance(), 1700689 - 5200 - 450000);
    final income = (await ledger.getMonth(december)).whereType<Income>().single;
    expect(income.receipt?.name, 'sueldo.pdf');
    final expense = (await ledger.getMonth(
      december,
    )).whereType<Expense>().single;
    expect(expense.items.single.name, 'Pan');
    expect(expense.receipt, isNull);
    expect(await ledger.getPlaces(ExpenseCategory.shop), ['Don Luis']);

    final todos = await TodoRepository(database).getAll();
    expect(todos.map((todo) => todo.status), [
      TodoStatus.pending,
      TodoStatus.done,
    ]);
    expect(todos.first.priority, TodoPriority.normal);

    final all = await bills.getMonth(january);
    expect(all.map((bill) => bill.name), [
      'Arriendo',
      'Luz',
      'Youtube',
      'Spotify',
      'Karate',
    ]);
    expect(all.first.setup.payUrl?.host, 'backoffice.assetplan.cl');
    expect(all.first.lastAmount, 450000);
    expect(all.map((bill) => bill.setup.isSubscription), [
      false,
      false,
      true,
      true,
      true,
    ]);
    // Only the bill that already existed can be overdue.
    expect((await bills.getUnpaidBefore(january)).map((bill) => bill.name), [
      'Luz',
    ]);
  });

  test('una suscripcion nunca atrasa y pide confirmar', () async {
    const setup = BillSetup(
      name: 'Nube',
      kind: BillKind.subscription,
      method: PayMethod.debit,
      chargeDay: 31,
    );
    await bills.add(setup, january);
    final bill = (await bills.getMonth(const Month(2027, 2))).last;
    expect(bill.setup.method, PayMethod.debit);
    expect(bill.dueDate, DateTime(2027, 2, 28));
    expect(bill.statusOn(DateTime(2027, 2, 27)), BillStatus.scheduled);
    expect(bill.statusOn(DateTime(2027, 2, 28)), BillStatus.toConfirm);
    expect(bill.statusOn(DateTime(2027, 6, 1)), BillStatus.toConfirm);
    expect(bill.lastAmount, isNull);
  });

  test('un dia 1 el pago del mes anterior aun cuenta', () async {
    expect((await bills.getMonth(december)).first.since, december);
    await database.close();
    await databaseFactoryFfi.deleteDatabase(path);
    database = openAt(DateTime(2027, 1, 1));
    final bill = (await BillsRepository(database).getMonth(december)).first;
    expect(bill.since, december);
  });

  test('el pago atrasa recien el dia 2 del mes siguiente', () async {
    final bill = (await bills.getMonth(december)).first;
    expect(bill.statusOn(DateTime(2026, 12, 31)), BillStatus.pending);
    expect(bill.statusOn(DateTime(2027, 1, 1, 23, 59)), BillStatus.pending);
    expect(bill.statusOn(DateTime(2027, 1, 2)), BillStatus.overdue);
    final november = (await bills.getMonth(const Month(2026, 11))).first;
    expect(november.statusOn(DateTime(2027, 1, 2)), BillStatus.untracked);
  });

  test(
    'un pago nuevo no nace atrasado y al quitarlo queda su historia',
    () async {
      expect(
        await bills.add(const BillSetup(name: 'Gimnasio'), january),
        isTrue,
      );
      expect(
        await bills.add(const BillSetup(name: ' gimnasio'), january),
        isFalse,
      );
      final unpaid = await bills.getUnpaidBefore(january);
      expect(unpaid.map((bill) => bill.name), isNot(contains('Gimnasio')));

      final gym = (await bills.getMonth(january)).last;
      expect(
        await bills.configure(gym.id, const BillSetup(name: 'Luz')),
        isFalse,
      );
      await bills.save(
        gym.copyWith(
          paid: true,
          amount: 20000,
          paidOn: DateTime(2027, 1, 5),
          receipt: null,
        ),
      );
      await bills.remove(gym.id);
      expect((await bills.getMonth(january)).last.name, 'Gimnasio');
      final february = await bills.getMonth(const Month(2027, 2));
      expect(february.map((bill) => bill.name), isNot(contains('Gimnasio')));
      expect(await ledger.balance(), -20000);

      expect(
        await bills.add(
          const BillSetup(name: 'Gimnasio'),
          const Month(2027, 2),
        ),
        isTrue,
      );
      expect((await bills.getMonth(const Month(2027, 2))).last.id, gym.id);
    },
  );

  test(
    'un recordatorio se guarda con el formato que lee el telefono',
    () async {
      final reminders = RemindersRepository(database);
      await reminders.save(
        Reminder(
          text: ' Dentista ',
          due: DateTime(2027, 3, 31, 9, 5),
          repeat: ReminderRepeat.monthly,
        ),
      );
      final db = await database.open();
      final row = (await db.query(AppDatabase.remindersTable)).single;
      expect(row['due'], '2027-03-31T09:05:00');
      expect(row['day'], 31);
      final saved = (await reminders.getAll()).single;
      expect(saved.text, 'Dentista');
      expect(saved.isUpcoming, isTrue);
      await reminders.delete(saved.id!);
      expect(await reminders.getAll(), isEmpty);
    },
  );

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
    expect(await bills.getUnpaidBefore(january), hasLength(9));
  });

  test('editar y eliminar un gasto actualiza el saldo', () async {
    await ledger.saveExpense(bakery(DateTime(2026, 12, 31)));
    final saved = (await ledger.getMonth(december)).single as Expense;
    expect(saved.receipt?.name, 'boleta.jpg');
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
