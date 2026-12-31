import 'package:dont4get/data/repositories/todo_repository.dart';
import 'package:dont4get/domain/models/todo_item.dart';
import 'package:dont4get/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTodoRepository implements TodoRepository {
  final List<TodoItem> items = [];
  int _nextId = 1;

  @override
  Future<List<TodoItem>> getAll() async => [...items];

  @override
  Future<TodoItem> add(String title) async {
    final now = DateTime.now();
    final item = TodoItem(
      id: _nextId++,
      title: title.trim(),
      completed: false,
      createdAt: now,
      updatedAt: now,
    );
    items.add(item);
    return item;
  }

  @override
  Future<void> setCompleted(int id, bool completed) async {
    final index = items.indexWhere((item) => item.id == id);
    items[index] = items[index].copyWith(completed: completed);
  }

  @override
  Future<void> updateTitle(int id, String title) async {
    final index = items.indexWhere((item) => item.id == id);
    items[index] = items[index].copyWith(title: title.trim());
  }

  @override
  Future<void> delete(int id) async {
    items.removeWhere((item) => item.id == id);
  }
}

void main() {
  const channel = MethodChannel('dontforget/call_blocking');

  testWidgets('sidebar navega al bloqueo y activa el rol', (tester) async {
    var held = false;
    var savedRules = <dynamic>[
      {'type': 'prefix', 'pattern': '+56 600 723'},
    ];

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'isRoleHeld':
            return held;
          case 'requestRole':
            held = true;
            return null;
          case 'getRules':
            return savedRules;
          case 'saveRules':
            savedRules = call.arguments as List<dynamic>;
            return true;
        }
        return null;
      },
    );

    await tester.pumpWidget(const D4GApp());
    await tester.pumpAndSettle();

    expect(find.text('1 regla configurada'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Llamadas'));
    await tester.pumpAndSettle();

    expect(find.text('Bloqueo desactivado'), findsOneWidget);
    expect(find.text('+56 600 723'), findsOneWidget);

    await tester.tap(find.text('Activar bloqueo'));
    await tester.pumpAndSettle();
    expect(find.text('Bloqueo activado'), findsOneWidget);

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });

  testWidgets('agrega y elimina reglas', (tester) async {
    var savedRules = <dynamic>[];

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'isRoleHeld':
            return true;
          case 'getRules':
            return savedRules;
          case 'saveRules':
            savedRules = call.arguments as List<dynamic>;
            return true;
        }
        return null;
      },
    );

    await tester.pumpWidget(const D4GApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Llamadas'));
    await tester.pumpAndSettle();

    expect(find.text('Sin reglas'), findsOneWidget);

    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Empieza con'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Numero exacto').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '+56 9 1234 5678');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('+56 9 1234 5678'), findsOneWidget);
    expect(find.text('Numero exacto'), findsOneWidget);
    expect(savedRules.length, 1);
    expect((savedRules.first as Map)['type'], 'exact');

    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('Sin reglas'), findsOneWidget);
    expect(savedRules, isEmpty);

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });

  testWidgets('muestra la ultima llamada y prueba un numero', (tester) async {
    final now = DateTime(2026, 12, 29, 17, 30);

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'isRoleHeld':
            return true;
          case 'getRules':
            return [
              {'type': 'prefix', 'pattern': '+56 600 723'},
              {'type': 'exact', 'pattern': '+56 9 3374 2562'},
            ];
          case 'getLastCall':
            return {
              'callCount': 1,
              'timestamp': now.millisecondsSinceEpoch,
              'rawHandle': 'tel:+56933742562',
              'normalized': '56933742562',
              'ruleCount': 2,
              'blocked': true,
              'matchedType': 'exact',
              'matchedPattern': '+56 9 3374 2562',
              'error': null,
            };
          case 'testNumber':
            return {
              'blocked': true,
              'matchedType': 'exact',
              'matchedPattern': '+56 9 3374 2562',
            };
        }
        return null;
      },
    );

    await tester.pumpWidget(const D4GApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Llamadas'));
    await tester.pumpAndSettle();

    expect(find.text('Ultima llamada recibida'), findsOneWidget);
    expect(
      find.textContaining('Bloqueada por la regla +56 9 3374 2562'),
      findsOneWidget,
    );

    await tester.tap(find.text('Probar numero'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '+56933742562');
    await tester.tap(find.text('Probar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Se bloquearia con la regla +56 9 3374 2562'),
      findsOneWidget,
    );

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });

  testWidgets('TODO agrega, completa y elimina tareas', (tester) async {
    final repository = _FakeTodoRepository();

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'isRoleHeld':
            return false;
          case 'getRules':
            return <dynamic>[];
          case 'getLastCall':
            return null;
        }
        return null;
      },
    );

    await tester.pumpWidget(D4GApp(todoRepository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TODO'));
    await tester.pumpAndSettle();

    expect(find.text('No tienes tareas todavia.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Comprar pan');
    await tester.tap(find.byTooltip('Agregar tarea'));
    await tester.pumpAndSettle();

    expect(find.text('Comprar pan'), findsOneWidget);
    expect(repository.items.single.title, 'Comprar pan');

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(repository.items.single.completed, isTrue);

    await tester.tap(find.byTooltip('Eliminar tarea'));
    await tester.pumpAndSettle();
    expect(find.text('No tienes tareas todavia.'), findsOneWidget);
    expect(repository.items, isEmpty);

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });
}
