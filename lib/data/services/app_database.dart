import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/month.dart';

class AppDatabase {
  AppDatabase({DatabaseFactory? factory, String? path, DateTime? now})
    : _factory = factory,
      _path = path,
      _now = now;

  static const databaseName = 'd4g.db';
  static const databaseVersion = 5;
  static const todosTable = 'todos';
  static const settingsTable = 'settings';
  static const billsTable = 'bills';
  static const billPaymentsTable = 'bill_payments';
  static const incomesTable = 'incomes';
  static const expensesTable = 'expenses';
  static const expenseItemsTable = 'expense_items';
  static const placesTable = 'places';
  static const remindersTable = 'reminders';
  static const notesTable = 'notes';
  static const trackedSinceKey = 'bills_tracked_since';

  final DatabaseFactory? _factory;
  final String? _path;
  final DateTime? _now;
  Future<Database>? _opening;

  Future<Database> open() {
    return _opening ??= _open().onError<Object>((error, stackTrace) {
      _opening = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    final databasePath =
        _path ?? p.join(await factory.getDatabasesPath(), databaseName);
    return factory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: databaseVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $todosTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        completed INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await _createFinanceTables(db);
    await _upgradeToVersion3(db);
    await _upgradeToVersion4(db);
    await _upgradeToVersion5(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createFinanceTables(db);
    }
    if (oldVersion < 3) {
      await _upgradeToVersion3(db);
    }
    if (oldVersion < 4) {
      await _upgradeToVersion4(db);
    }
    if (oldVersion < 5) {
      await _upgradeToVersion5(db);
    }
  }

  // On the first of a month, last month's bills are still payable.
  Month get _payableMonth {
    final now = _now ?? DateTime.now();
    return Month.of(DateTime(now.year, now.month, now.day - 1));
  }

  Future<void> _upgradeToVersion3(Database db) async {
    final batch = db.batch()
      ..execute("ALTER TABLE $billsTable ADD COLUMN since TEXT")
      ..execute(
        'ALTER TABLE $billsTable ADD COLUMN active INTEGER NOT NULL DEFAULT 1',
      )
      ..execute(
        'UPDATE $billsTable SET since = '
        "(SELECT value FROM $settingsTable WHERE key = '$trackedSinceKey')",
      )
      ..execute('ALTER TABLE $expensesTable ADD COLUMN receipt_file TEXT')
      ..execute('ALTER TABLE $expensesTable ADD COLUMN receipt_name TEXT')
      ..execute('''
        CREATE TABLE $remindersTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          text TEXT NOT NULL,
          due TEXT NOT NULL,
          repeat TEXT NOT NULL,
          day INTEGER NOT NULL,
          state TEXT NOT NULL,
          snoozed_until TEXT
        )
      ''');
    for (final name in ['Youtube', 'Spotify', 'Karate']) {
      batch.insert(billsTable, {'name': name, 'since': _payableMonth.key});
    }
    await batch.commit(noResult: true);
  }

  Future<void> _upgradeToVersion4(Database db) async {
    final batch = db.batch()
      ..execute(
        'ALTER TABLE $todosTable ADD COLUMN started INTEGER NOT NULL DEFAULT 0',
      )
      ..execute(
        "ALTER TABLE $todosTable ADD COLUMN priority TEXT NOT NULL "
        "DEFAULT 'normal'",
      )
      ..execute('ALTER TABLE $todosTable ADD COLUMN project TEXT')
      ..execute('ALTER TABLE $todosTable ADD COLUMN reminded_at INTEGER')
      ..execute('''
        CREATE TABLE $notesTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          text TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
    await batch.commit(noResult: true);
  }

  Future<void> _upgradeToVersion5(Database db) async {
    final batch = db.batch();
    for (final column in [
      "kind TEXT NOT NULL DEFAULT 'account'",
      'pay_url TEXT',
      'client_number TEXT',
      'uses_bank INTEGER NOT NULL DEFAULT 0',
      'method TEXT',
      'charge_day INTEGER NOT NULL DEFAULT 1',
    ]) {
      batch.execute('ALTER TABLE $billsTable ADD COLUMN $column');
    }
    const sites = {
      'Arriendo': 'https://backoffice.assetplan.cl/login',
      'Luz':
          'https://sencillito.com/pagos-de-la-factura'
          '?industriaId=13&convenioId=6001',
      'Agua': 'https://www.aguasandinas.cl/web/aguasandinas/pagar-mi-cuenta',
      'Telefono': 'https://miperfil.entel.cl/PagoUnificado/Home',
      'Internet Hogar': 'https://renuevate.movistar.cl/',
    };
    void configure(String name, Map<String, Object?> values) => batch.update(
      billsTable,
      values,
      where: 'name = ? COLLATE NOCASE',
      whereArgs: [name],
    );
    sites.forEach((name, url) => configure(name, {'pay_url': url}));
    configure('Gastos Comunes', {'uses_bank': 1});
    for (final name in ['Youtube', 'Spotify', 'Karate']) {
      configure(name, {'kind': 'subscription', 'method': 'credit'});
    }
    await batch.commit(noResult: true);
  }

  Future<void> _createFinanceTables(Database db) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE $settingsTable (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''')
      ..execute('''
        CREATE TABLE $billsTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL UNIQUE
        )
      ''')
      ..execute('''
        CREATE TABLE $billPaymentsTable (
          bill_id INTEGER NOT NULL,
          month TEXT NOT NULL,
          paid INTEGER NOT NULL,
          amount INTEGER,
          paid_on TEXT,
          receipt_file TEXT,
          receipt_name TEXT,
          PRIMARY KEY (bill_id, month)
        )
      ''')
      ..execute('''
        CREATE TABLE $incomesTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          amount INTEGER NOT NULL,
          date TEXT NOT NULL,
          receipt_file TEXT,
          receipt_name TEXT
        )
      ''')
      ..execute('''
        CREATE TABLE $expensesTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          category TEXT NOT NULL,
          place TEXT,
          date TEXT NOT NULL
        )
      ''')
      ..execute('''
        CREATE TABLE $expenseItemsTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          expense_id INTEGER NOT NULL,
          name TEXT NOT NULL,
          cost INTEGER NOT NULL
        )
      ''')
      ..execute(
        'CREATE INDEX expense_items_by_expense '
        'ON $expenseItemsTable (expense_id)',
      )
      ..execute('''
        CREATE TABLE $placesTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          category TEXT NOT NULL,
          name TEXT NOT NULL COLLATE NOCASE,
          UNIQUE (category, name)
        )
      ''');
    const bills = [
      'Arriendo',
      'Luz',
      'Agua',
      'Telefono',
      'Internet Hogar',
      'Gastos Comunes',
    ];
    for (final name in bills) {
      batch.insert(billsTable, {'name': name});
    }
    const places = {
      'super': ['Lider', 'Santa Isabel', 'Jumbo', 'Tottus', 'Distribuidora'],
      'negocio': ['Rincon Pan', 'Tiendita'],
    };
    for (final MapEntry(key: category, value: names) in places.entries) {
      for (final name in names) {
        batch.insert(placesTable, {'category': category, 'name': name});
      }
    }
    batch.insert(settingsTable, {
      'key': trackedSinceKey,
      'value': _payableMonth.key,
    });
    await batch.commit(noResult: true);
  }

  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) {
      await (await opening).close();
    }
  }
}
