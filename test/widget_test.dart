import 'package:dont4get/ui/features/shell/section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

void main() {
  setUpAll(setUpApp);

  testWidgets('activa el bloqueo y muestra las llamadas revisadas', (
    tester,
  ) async {
    final app = AppHarness(tester)
      ..history = [
        {
          'timestamp': DateTime(2026, 12, 29, 17, 30).millisecondsSinceEpoch,
          'rawHandle': '+56600723123',
          'blocked': true,
          'matchedPattern': '+56 600 723',
          'failed': false,
        },
      ];
    await app.start();
    await app.open('Llamadas');
    expect(find.text('Bloqueo desactivado'), findsOneWidget);
    expect(find.textContaining('Bloqueada por +56 600 723'), findsOneWidget);

    await app.tapText('Activar bloqueo');
    expect(find.text('Bloqueo activado'), findsOneWidget);

    await app.tapText('Probar numero');
    await app.enter('Numero', '+56600723123');
    await app.tapText('Probar');
    expect(find.textContaining('Se bloquearia con la regla'), findsOneWidget);
  });

  testWidgets('agrega y elimina reglas', (tester) async {
    final app = AppHarness(tester)..rules = [];
    await app.start();
    await app.open('Llamadas');
    expect(find.text('Sin reglas'), findsOneWidget);

    await app.tapText('Agregar');
    await app.tapText('Empieza con');
    await app.tapText('Numero exacto');
    await app.enter('Numero o patron', '+56 9 1234 5678');
    await app.tapText('Guardar');
    expect(find.text('+56 9 1234 5678'), findsOneWidget);
    expect((app.rules.single as Map)['type'], 'exact');

    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    expect(app.rules, isEmpty);
  });

  testWidgets('TODO agrega, completa y elimina con confirmacion', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('TODO');
    await tester.enterText(find.byType(TextField), 'Comprar pan');
    await tester.tap(find.byTooltip('Agregar tarea'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect((await app.services.todos.getAll()).single.completed, isTrue);

    await tester.tap(find.byTooltip('Eliminar tarea'));
    await tester.pumpAndSettle();
    await app.tapText('Cancelar');
    expect(find.text('Comprar pan'), findsOneWidget);
    await tester.tap(find.byTooltip('Eliminar tarea'));
    await tester.pumpAndSettle();
    await app.tapText('Eliminar');
    expect(find.text('Comprar pan'), findsNothing);
  });

  testWidgets('ingresos, gastos y pagos mueven el mismo saldo', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Gastos globales');

    await app.tapButton('Ingreso');
    await app.enter('Monto', '1700689');
    await app.tapText('Adjuntar comprobante');
    expect(find.text('liquidacion.pdf'), findsOneWidget);
    await app.tapText('Guardar');
    expect(find.text(r'$1 700 689'), findsWidgets);
    expect(app.deletedReceipts, isEmpty);

    await app.tapButton('Gasto');
    expect(find.text('Supermercado'), findsOneWidget);
    await app.tapText('Super');
    await app.tapText('Restorant');
    expect(find.text('Supermercado'), findsNothing);
    await app.tapText('Restorant');
    await app.tapText('Negocio');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await app.tapText('Rincon Pan');
    await app.enter('Nombre', 'Pan');
    await app.enter('Costo', '1200');
    await app.tapText('Agregar item');
    await app.enter('Nombre', 'Queso', at: 1);
    await app.enter('Costo', '4000', at: 1);
    await app.tapText('Ingresar');
    expect(find.text('Rincon Pan'), findsOneWidget);
    expect(find.text('Pan, Queso'), findsOneWidget);
    expect(find.text(r'$1 695 489'), findsOneWidget);

    await app.open('Pagos del mes');
    await app.tapText('Arriendo');
    await app.tapText('Guardar');
    expect(find.text('Ingresa el monto pagado'), findsOneWidget);
    await app.enter('Monto pagado', '450000');
    await app.tapText('Guardar');
    expect(find.text('1 de 6 pagados'), findsOneWidget);

    await app.open('Gastos globales');
    expect(find.text(r'$1 245 489'), findsOneWidget);
    expect(find.text('Arriendo'), findsOneWidget);

    await tester.tap(find.byTooltip('Eliminar').first);
    await tester.pumpAndSettle();
    await app.tapText('Eliminar');
    expect(app.deletedReceipts, ['copy.pdf']);
    expect(await app.services.ledger.balance(), -455200);
  });

  testWidgets('agregar otro lugar lo deja elegido', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Gastos globales');
    await app.tapButton('Gasto');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await app.tapText('Agregar otro');
    await app.enter('Supermercado', 'Unimarc', at: 0);
    await app.tapText('Agregar');
    expect(find.text('Unimarc'), findsOneWidget);
    await app.enter('Nombre', 'Arroz');
    await app.enter('Costo', '1500');
    await app.tapText('Ingresar');
    expect(find.text('Unimarc'), findsOneWidget);
  });

  testWidgets('cancelar un ingreso descarta el comprobante copiado', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Gastos globales');
    await app.tapButton('Ingreso');
    await app.tapText('Adjuntar comprobante');
    await app.tapText('Cancelar');
    expect(app.deletedReceipts, ['copy.pdf']);
  });

  testWidgets('timer y cronometro', (tester) async {
    final app = AppHarness(tester)..openClock = true;
    await app.start();
    expect(find.text('Iniciar'), findsOneWidget);
    await app.tapText('10 min');
    await tester.tap(find.text('Iniciar'));
    await tester.pump();
    await tester.pump();
    expect(app.clock['timerTotal'], 600000);
    expect(find.textContaining(':'), findsOneWidget);
    await tester.tap(find.text('Pausar'));
    await tester.pumpAndSettle();
    expect(find.text('Seguir'), findsOneWidget);
    await app.tapText('Cancelar');

    await app.tapText('Cronometro');
    await tester.tap(find.text('Iniciar'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Pausar'));
    await tester.pumpAndSettle();
    expect(find.text('1:05.4', findRichText: true), findsOneWidget);
  });

  testWidgets('las pantallas caben con letra grande', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = AppHarness(tester);
    await app.start();
    for (final section in Section.values) {
      await app.open(section.label);
    }
    await app.open('Pagos del mes');
    await app.tapText('Internet Hogar');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await app.open('Gastos globales');
    await app.tapButton('Gasto');
    await app.tapText('Agregar item');
    expect(tester.takeException(), isNull);
  });

  testWidgets('el teclado no tapa el boton del formulario', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Pagos del mes');
    await app.tapText('Luz');
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await tester.pumpAndSettle();
    final keyboardTop = (2340 - 900) / 2.75;
    expect(
      tester.getBottomLeft(find.text('Guardar')).dy,
      lessThan(keyboardTop),
    );
  });

  testWidgets('el tema elegido se recuerda', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await app.tapText('Tema oscuro');
    expect(find.text('Tema claro'), findsOneWidget);
    await app.services.theme.load();
    expect(app.services.theme.value, ThemeMode.dark);
  });
}
