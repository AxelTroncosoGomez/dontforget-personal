import '../../domain/models/month.dart';
import '../../domain/models/reminder.dart';
import '../services/app_database.dart';

class RemindersRepository {
  RemindersRepository(this._database);

  final AppDatabase _database;

  Future<List<Reminder>> getAll() async {
    final db = await _database.open();
    final rows = await db.query(AppDatabase.remindersTable, orderBy: 'due');
    return rows.map(_fromRow).toList();
  }

  /// Saving always leaves the reminder waiting for its date.
  Future<void> save(Reminder reminder) async {
    final db = await _database.open();
    final values = {
      'text': reminder.text.trim(),
      'due': _format(reminder.due),
      'repeat': reminder.repeat.name,
      'day': reminder.due.day,
      'state': ReminderState.pending.name,
      'snoozed_until': null,
    };
    if (reminder.id == null) {
      await db.insert(AppDatabase.remindersTable, values);
    } else {
      await db.update(
        AppDatabase.remindersTable,
        values,
        where: 'id = ?',
        whereArgs: [reminder.id],
      );
    }
  }

  Future<void> delete(int id) async {
    final db = await _database.open();
    await db.delete(
      AppDatabase.remindersTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Local time without a zone. The phone side parses this exact format.
  static String _format(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${dayKey(time)}T'
        '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }

  static Reminder _fromRow(Map<String, Object?> row) {
    final snoozed = row['snoozed_until'] as String?;
    return Reminder(
      id: row['id']! as int,
      text: row['text']! as String,
      due: DateTime.parse(row['due']! as String),
      repeat: ReminderRepeat.values.byName(row['repeat']! as String),
      state: ReminderState.values.byName(row['state']! as String),
      snoozedUntil: snoozed == null ? null : DateTime.parse(snoozed),
    );
  }
}
