import 'package:dont4get/data/repositories/todo_repository.dart';
import 'package:dont4get/domain/models/todo_item.dart';
import 'package:dont4get/ui/features/todo/todo_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeTodoRepository implements TodoRepository {
  final List<TodoItem> items = [];
  bool fail = false;
  int _nextId = 1;

  @override
  Future<List<TodoItem>> getAll() async {
    if (fail) {
      throw Exception('fallo');
    }
    final result = [...items];
    result.sort((a, b) {
      if (a.completed != b.completed) {
        return a.completed ? 1 : -1;
      }
      return b.createdAt.compareTo(a.createdAt);
    });
    return result;
  }

  @override
  Future<void> add(String title, {String? project}) async {
    if (fail) {
      throw Exception('fallo');
    }
    final now = DateTime.now();
    items.add(
      TodoItem(
        id: _nextId++,
        title: title.trim(),
        project: project,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<void> update(TodoItem item) async {
    if (fail) {
      throw Exception('fallo');
    }
    items[items.indexWhere((other) => other.id == item.id)] = item;
  }

  @override
  Future<void> delete(int id) async {
    if (fail) {
      throw Exception('fallo');
    }
    items.removeWhere((item) => item.id == id);
  }
}

void main() {
  late FakeTodoRepository repository;
  late TodoViewModel viewModel;

  setUp(() {
    repository = FakeTodoRepository();
    viewModel = TodoViewModel(repository);
  });

  tearDown(() {
    viewModel.dispose();
  });

  test('load populates tasks and marks them as loaded', () async {
    repository.items.add(
      TodoItem(
        id: 1,
        title: 'Existente',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );

    await viewModel.load();

    expect(viewModel.hasLoaded, isTrue);
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.todos.single.title, 'Existente');
  });

  test('add trims titles and ignores empty input', () async {
    await viewModel.add('  Comprar pan  ');
    await viewModel.add('   ');

    expect(viewModel.todos.single.title, 'Comprar pan');
    expect(repository.items.length, 1);
  });

  test('toggle changes completion state and reloads', () async {
    await viewModel.add('Tarea');
    final item = viewModel.todos.single;

    await viewModel.toggle(item);

    expect(viewModel.todos.single.completed, isTrue);
    expect(repository.items.single.completed, isTrue);
  });

  test('delete removes the task', () async {
    await viewModel.add('Original');
    await viewModel.delete(viewModel.todos.single.id);
    expect(viewModel.todos, isEmpty);
  });

  test('new tasks join the selected project', () async {
    final now = DateTime(2026);
    repository.items.add(
      TodoItem(
        id: 90,
        title: 'Pintar',
        project: 'Casa',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await viewModel.add('Suelta');
    expect(viewModel.projects, ['Casa']);

    viewModel.selectProject('Casa');
    await viewModel.add('Lijar');
    expect(viewModel.visible.map((item) => item.title), ['Lijar', 'Pintar']);

    for (final item in viewModel.visible) {
      await viewModel.delete(item.id);
    }
    expect(viewModel.selectedProject, isNull);
    expect(viewModel.visible.single.title, 'Suelta');
  });

  test('exposes user-friendly errors and recovers on retry', () async {
    repository.fail = true;

    await viewModel.load();
    expect(viewModel.hasLoaded, isFalse);
    expect(viewModel.errorMessage, 'No se pudieron cargar las tareas.');

    await viewModel.add('No se guarda');
    expect(viewModel.errorMessage, 'No se pudo agregar la tarea.');

    repository.fail = false;
    await viewModel.load();
    expect(viewModel.hasLoaded, isTrue);
    expect(viewModel.errorMessage, isNull);
  });
}
