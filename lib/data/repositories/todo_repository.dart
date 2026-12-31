import '../../domain/models/todo_item.dart';
import '../services/app_database.dart';

class TodoRepository {
  TodoRepository(this._database);

  final AppDatabase _database;

  Future<List<TodoItem>> getAll() async {
    final db = await _database.open();
    final rows = await db.query(
      AppDatabase.todosTable,
      orderBy: 'completed ASC, created_at DESC',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<TodoItem> add(String title) async {
    final trimmed = _normalizeTitle(title);
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final db = await _database.open();
    final id = await db.insert(AppDatabase.todosTable, {
      'title': trimmed,
      'completed': 0,
      'created_at': timestamp,
      'updated_at': timestamp,
    });
    return TodoItem(
      id: id,
      title: trimmed,
      completed: false,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> setCompleted(int id, bool completed) async {
    final db = await _database.open();
    await db.update(
      AppDatabase.todosTable,
      {
        'completed': completed ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateTitle(int id, String title) async {
    final trimmed = _normalizeTitle(title);
    final db = await _database.open();
    await db.update(
      AppDatabase.todosTable,
      {
        'title': trimmed,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(int id) async {
    final db = await _database.open();
    await db.delete(
      AppDatabase.todosTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  String _normalizeTitle(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'La tarea no puede estar vacia');
    }
    return trimmed;
  }

  TodoItem _fromRow(Map<String, Object?> row) {
    return TodoItem(
      id: row['id']! as int,
      title: row['title']! as String,
      completed: (row['completed']! as int) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at']! as int),
    );
  }
}
