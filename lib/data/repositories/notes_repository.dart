import '../../domain/models/note.dart';
import '../services/app_database.dart';

class NotesRepository {
  NotesRepository(this._database);

  final AppDatabase _database;

  Future<List<Note>> getAll() async {
    final db = await _database.open();
    final rows = await db.query(
      AppDatabase.notesTable,
      orderBy: 'updated_at DESC, id DESC',
    );
    return [
      for (final row in rows)
        Note(
          id: row['id']! as int,
          text: row['text']! as String,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(
            row['updated_at']! as int,
          ),
        ),
    ];
  }

  Future<void> add(String text) async {
    final db = await _database.open();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert(AppDatabase.notesTable, {
      'text': text.trim(),
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> update(int id, String text) async {
    final db = await _database.open();
    await db.update(
      AppDatabase.notesTable,
      {
        'text': text.trim(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(int id) async {
    final db = await _database.open();
    await db.delete(AppDatabase.notesTable, where: 'id = ?', whereArgs: [id]);
  }
}
