import 'dart:io';

import 'package:dont4get/data/repositories/todo_repository.dart';
import 'package:dont4get/data/services/app_database.dart';
import 'package:dont4get/domain/models/todo_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late String dbPath;
  late AppDatabase database;
  late TodoRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('d4g_todo_test_');
    dbPath = p.join(tempDir.path, 'test.db');
    database = AppDatabase(factory: databaseFactoryFfi, path: dbPath);
    repository = TodoRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<List<String>> titles() async => [
    for (final item in await repository.getAll()) item.title,
  ];

  test('orders by status and then by priority', () async {
    for (final title in ['  Baja  ', 'Alta', 'En curso', 'Hecha']) {
      await repository.add(title);
    }
    final [done, doing, high, low] = await repository.getAll();
    TodoItem change(TodoItem item, TodoStatus status, TodoPriority priority) =>
        TodoItem(
          id: item.id,
          title: item.title,
          status: status,
          priority: priority,
          createdAt: item.createdAt,
          updatedAt: item.updatedAt,
        );
    await repository.update(change(done, TodoStatus.done, TodoPriority.high));
    await repository.update(change(doing, TodoStatus.doing, TodoPriority.low));
    await repository.update(
      change(high, TodoStatus.pending, TodoPriority.high),
    );
    await repository.update(change(low, TodoStatus.pending, TodoPriority.low));
    expect(await titles(), ['En curso', 'Alta', 'Baja', 'Hecha']);
  });

  test('update, delete and reopening keep the data right', () async {
    await repository.add('Original', project: 'Casa');
    final item = (await repository.getAll()).single;
    expect(item.project, 'Casa');
    await repository.update(
      TodoItem(
        id: item.id,
        title: '  Editada  ',
        status: TodoStatus.doing,
        project: '  ',
        createdAt: item.createdAt,
        updatedAt: item.updatedAt,
      ),
    );
    await database.close();

    database = AppDatabase(factory: databaseFactoryFfi, path: dbPath);
    repository = TodoRepository(database);
    final saved = (await repository.getAll()).single;
    expect(saved.title, 'Editada');
    expect(saved.status, TodoStatus.doing);
    expect(saved.project, isNull);

    await repository.delete(saved.id);
    expect(await repository.getAll(), isEmpty);
  });

  test('rejects empty titles', () async {
    await expectLater(repository.add('   '), throwsA(isA<ArgumentError>()));
  });
}
