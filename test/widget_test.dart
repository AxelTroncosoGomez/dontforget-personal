import 'package:dont4get/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
