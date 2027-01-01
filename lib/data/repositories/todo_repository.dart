import '../../domain/models/todo_item.dart';
import '../services/app_database.dart';

class TodoRepository {
  TodoRepository(this._database);

  final AppDatabase _database;

  /// In progress first, then pending and done, each by priority.
  Future<List<TodoItem>> getAll() async {
    final db = await _database.open();
    final rows = await db.query(
      AppDatabase.todosTable,
      orderBy: 'created_at DESC, id DESC',
    );
    final items = rows.map(_fromRow).toList();
    return [
      for (final status in TodoStatus.values)
        for (final priority in TodoPriority.values)
          ...items.where(
            (item) => item.status == status && item.priority == priority,
          ),
    ];
  }

  Future<void> add(String title, {String? project}) async {
    final db = await _database.open();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert(AppDatabase.todosTable, {
      'title': _normalizeTitle(title),
      'project': project,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> update(TodoItem item) async {
    final project = item.project?.trim() ?? '';
    final db = await _database.open();
    await db.update(
      AppDatabase.todosTable,
      {
        'title': _normalizeTitle(item.title),
        'completed': item.completed ? 1 : 0,
        'started': item.status == TodoStatus.doing ? 1 : 0,
        'priority': item.priority.name,
        'project': project.isEmpty ? null : project,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> delete(int id) async {
    final db = await _database.open();
    await db.delete(AppDatabase.todosTable, where: 'id = ?', whereArgs: [id]);
  }

  String _normalizeTitle(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be empty');
    }
    return trimmed;
  }

  TodoItem _fromRow(Map<String, Object?> row) {
    return TodoItem(
      id: row['id']! as int,
      title: row['title']! as String,
      status: row['completed'] == 1
          ? TodoStatus.done
          : row['started'] == 1
          ? TodoStatus.doing
          : TodoStatus.pending,
      priority: TodoPriority.values.byName(row['priority']! as String),
      project: row['project'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at']! as int),
    );
  }
}
