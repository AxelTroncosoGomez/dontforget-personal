import 'dart:io';

import 'package:dont4get/data/repositories/todo_repository.dart';
import 'package:dont4get/data/services/app_database.dart';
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

  test('add trims titles and returns pending tasks first', () async {
    final first = await repository.add('  Primera tarea  ');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final second = await repository.add('Segunda tarea');

    expect(first.title, 'Primera tarea');
    expect(second.title, 'Segunda tarea');

    var todos = await repository.getAll();
    expect(todos.map((item) => item.title), ['Segunda tarea', 'Primera tarea']);

    await repository.setCompleted(first.id, true);
    todos = await repository.getAll();
    expect(todos.map((item) => item.title), ['Segunda tarea', 'Primera tarea']);
    expect(todos.first.completed, isFalse);
    expect(todos.last.completed, isTrue);
  });

  test('setCompleted toggles completion state', () async {
    final item = await repository.add('Tarea');
    await repository.setCompleted(item.id, true);

    var todos = await repository.getAll();
    expect(todos.single.completed, isTrue);

    await repository.setCompleted(item.id, false);
    todos = await repository.getAll();
    expect(todos.single.completed, isFalse);
  });

  test('updateTitle and delete modify stored tasks', () async {
    final item = await repository.add('Original');
    await repository.updateTitle(item.id, '  Editada  ');

    var todos = await repository.getAll();
    expect(todos.single.title, 'Editada');

    await repository.delete(item.id);
    todos = await repository.getAll();
    expect(todos, isEmpty);
  });

  test('data persists after closing and reopening the database', () async {
    final item = await repository.add('Persistente');
    await repository.setCompleted(item.id, true);
    await database.close();

    database = AppDatabase(factory: databaseFactoryFfi, path: dbPath);
    repository = TodoRepository(database);

    final todos = await repository.getAll();
    expect(todos.single.title, 'Persistente');
    expect(todos.single.completed, isTrue);
  });

  test('rejects empty titles', () async {
    await expectLater(repository.add('   '), throwsA(isA<ArgumentError>()));

    final item = await repository.add('Valida');
    await expectLater(
      repository.updateTitle(item.id, '  '),
      throwsA(isA<ArgumentError>()),
    );
  });
}
