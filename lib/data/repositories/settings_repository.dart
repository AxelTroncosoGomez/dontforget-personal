import 'package:sqflite/sqflite.dart';

import '../services/app_database.dart';

class SettingsRepository {
  SettingsRepository(this._database);

  final AppDatabase _database;

  Future<String?> read(String key) async {
    final db = await _database.open();
    final rows = await db.query(
      AppDatabase.settingsTable,
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> write(String key, String value) async {
    final db = await _database.open();
    await db.insert(AppDatabase.settingsTable, {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
