import '../../domain/models/ledger.dart';
import '../../domain/models/search_entry.dart';
import '../services/app_database.dart';
import 'notes_repository.dart';
import 'reminders_repository.dart';
import 'todo_repository.dart';

class SearchRepository {
  SearchRepository(this._database)
    : _notes = NotesRepository(_database),
      _todos = TodoRepository(_database),
      _reminders = RemindersRepository(_database);

  final AppDatabase _database;
  final NotesRepository _notes;
  final TodoRepository _todos;
  final RemindersRepository _reminders;

  Future<List<SearchEntry>> getAll() async => [
    for (final note in await _notes.getAll()) NoteEntry(note),
    for (final todo in await _todos.getAll()) TodoEntry(todo),
    for (final reminder in await _reminders.getAll()) ReminderEntry(reminder),
    ...await _purchases(),
  ];

  Future<List<PurchaseEntry>> _purchases() async {
    final db = await _database.open();
    final rows = await db.rawQuery('''
      SELECT i.name, i.cost, e.category, e.place, e.date
      FROM ${AppDatabase.expenseItemsTable} i
      JOIN ${AppDatabase.expensesTable} e ON e.id = i.expense_id
      ORDER BY e.date DESC, i.id
    ''');
    return [
      for (final row in rows)
        PurchaseEntry(
          name: row['name']! as String,
          cost: row['cost']! as int,
          place:
              row['place'] as String? ??
              ExpenseCategory.fromKey(row['category']! as String).label,
          date: DateTime.parse(row['date']! as String),
        ),
    ];
  }
}
