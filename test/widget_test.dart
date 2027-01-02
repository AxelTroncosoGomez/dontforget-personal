import 'package:dont4get/domain/models/ledger.dart';
import 'package:dont4get/domain/models/month.dart';
import 'package:dont4get/ui/core/format/dates.dart';
import 'package:dont4get/ui/core/widgets/month_chart.dart';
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
    expect(find.text(r'-$5 200'), findsNWidgets(2));
    expect(find.text(r'+$1 700 689'), findsNWidgets(2));

    await app.open('Pagos del mes');
    await app.tapText('Arriendo');
    await app.tapText('Guardar');
    expect(find.text('Ingresa el monto pagado'), findsOneWidget);
    await app.enter('Monto pagado', '450000');
    await app.tapText('Guardar');
    expect(find.text('1 de 9 pagados'), findsOneWidget);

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
    final app = AppHarness(tester)..openRequest = 'clock';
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
    final bills = app.services.bills;
    final rent = (await bills.getMonth(Month.of(DateTime.now()))).first;
    await bills.save(
      rent.copyWith(
        paid: true,
        amount: 1450000,
        paidOn: DateTime.now(),
        receipt: null,
      ),
    );
    await app.open('Pagos del mes');
    await app.tapText('Ver estadisticas');
    expect(find.byType(MonthChart), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Internet Hogar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await app.tapText('Internet Hogar');
    await tester.tap(find.byTooltip('Editar pago'));
    await tester.pumpAndSettle();
    await app.tapText('Suscripcion');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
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

  testWidgets('la boleta de un gasto se ve desde la lista', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Gastos globales');
    await app.tapButton('Gasto');
    await app.tapText('Super');
    await app.tapText('Online');
    await app.enter('Nombre', 'Libro');
    await app.enter('Costo', '9990');
    await tester.scrollUntilVisible(
      find.text('Adjuntar boleta'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await app.tapText('Adjuntar boleta');
    await app.tapText('Ingresar');

    await tester.tap(find.byTooltip('Ver archivo'));
    await tester.pumpAndSettle();
    expect(find.text('Pagina 1 de 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Pagina siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Pagina 2 de 2'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    await app.tapText('Eliminar');
    expect(app.deletedReceipts, ['copy.pdf']);
  });

  testWidgets('un movimiento largo ocupa el mismo alto', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    final now = DateTime.now();
    Future<void> add(String place, String item) =>
        app.services.ledger.saveExpense(
          Expense(
            category: ExpenseCategory.shop,
            place: place,
            date: now,
            items: [ExpenseItem(name: item, cost: 123456789)],
          ),
        );
    await add('Kiosko', 'Pan');
    await add('Almacen con un nombre larguisimo ' * 3, 'Queso mantecoso ' * 9);
    await app.open('Gastos globales');
    double height(String text) {
      final row = find.ancestor(
        of: find.textContaining(text).first,
        matching: find.byType(Row),
      );
      return tester.getSize(row.last).height;
    }

    expect(height('Almacen'), height('Kiosko'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('agrega, renombra y quita un pago del mes', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Pagos del mes');
    Future<void> addBill(String name) async {
      await tester.scrollUntilVisible(
        find.text('Agregar pago'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await app.tapText('Agregar pago');
      await app.enter('Nombre', name);
      await app.tapText('Guardar');
    }

    await addBill('Gimnasio');
    expect(find.text('Gimnasio'), findsOneWidget);
    await addBill('gimnasio');
    expect(find.text('Ya tienes un pago con ese nombre'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await app.tapText('Gimnasio');
    await tester.tap(find.byTooltip('Editar pago'));
    await tester.pumpAndSettle();
    await app.enter('Nombre', 'Piscina');
    await app.tapText('Guardar');
    await tester.tap(find.byTooltip('Quitar pago'));
    await tester.pumpAndSettle();
    await app.tapText('Quitar');
    expect(find.text('Agregar pago'), findsOneWidget);
    expect(find.text('Piscina'), findsNothing);
  });

  testWidgets('crea, edita y elimina un recordatorio', (tester) async {
    final app = AppHarness(tester)..notificationsEnabled = false;
    await app.start();
    await app.open('Recordatorios');
    expect(find.text('Las notificaciones estan bloqueadas.'), findsOneWidget);
    await app.tapText('Nuevo recordatorio');
    await app.tapText('Guardar');
    expect(find.text('Escribe que quieres recordar'), findsOneWidget);
    await app.enter('Que quieres recordar', 'Renovar carnet');
    await app.tapText('Mañana a las 9');
    await app.tapText('No se repite');
    await app.tapText('Todos los meses');
    final before = app.syncs;
    await app.tapText('Guardar');
    expect(app.syncs, before + 1);
    expect(find.text('Renovar carnet'), findsOneWidget);
    expect(find.text('Mañana, 09:00. Todos los meses'), findsOneWidget);

    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await app.enter('Que quieres recordar', 'Renovar pasaporte');
    await app.tapText('Guardar');
    expect(find.text('Renovar pasaporte'), findsOneWidget);
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    await app.tapText('Eliminar');
    expect(find.text('No tienes recordatorios pendientes'), findsOneWidget);
  });

  testWidgets('los avisos de pagos se apagan en ajustes', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Ajustes');
    expect(find.text('10:00'), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.text('10:00'), findsNothing);
    expect(await app.services.settings.read('bill_alerts'), 'off');
  });

  testWidgets('un aviso abre su seccion', (tester) async {
    final app = AppHarness(tester)..openRequest = 'reminders';
    await app.start();
    expect(find.text('Nuevo recordatorio'), findsOneWidget);
  });

  testWidgets('una tarea cambia de estado, prioridad y proyecto', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    await app.services.todos.add('Comprar pan');
    await app.services.todos.add('Pintar reja');
    await app.open('TODO');
    await app.tapText('Pintar reja');
    await app.tapText('En curso');
    await app.tapText('Alta');
    await app.enter('Proyecto (opcional)', 'Casa');
    await app.tapText('Guardar');
    expect(find.text('En curso'), findsOneWidget);
    expect(find.text('Prioridad alta, Casa'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Casa'));
    await tester.pumpAndSettle();
    expect(find.text('Comprar pan'), findsNothing);
    await app.tapText('Todos');
    expect(find.text('Comprar pan'), findsOneWidget);
  });

  testWidgets('las notas se filtran por etiqueta y se editan', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Notas');
    expect(find.text('Aun no tienes notas'), findsOneWidget);
    Future<void> add(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await app.tapText('Guardar nota');
    }

    await add('Regalo para Ana #Cumple #ideas');
    await add('Ver arriendo del local');
    await tester.tap(find.widgetWithText(ChoiceChip, '#cumple'));
    await tester.pumpAndSettle();
    expect(find.text('Ver arriendo del local'), findsNothing);

    await app.tapText('Regalo para Ana #Cumple #ideas');
    await tester.enterText(find.byType(TextField), 'Regalo listo');
    await app.tapText('Guardar');
    expect(find.text('Regalo listo'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);

    await app.tapText('Regalo listo');
    await tester.tap(find.byTooltip('Eliminar nota'));
    await tester.pumpAndSettle();
    await app.tapText('Eliminar');
    expect(find.text('Regalo listo'), findsNothing);
    expect(find.text('Ver arriendo del local'), findsOneWidget);
  });

  testWidgets('guia para que los avisos suenen con la app cerrada', (
    tester,
  ) async {
    final app = AppHarness(tester)
      ..background = {
        'needsAutostart': true,
        'batteryUnrestricted': false,
        'late': true,
      };
    await app.start();
    await app.open('Recordatorios');
    await app.tapText('Arreglar');
    await app.tapText('Abrir lista');
    await app.tapText('Permitir');
    expect(app.openedSettings, ['openAutostart', 'requestBattery']);

    await tester.scrollUntilVisible(
      find.text('Probar ahora'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await app.tapText('Probar ahora');
    expect(app.background['late'], isFalse);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Arreglar'), findsNothing);
    expect(find.text('Configurar'), findsNothing);
    expect(find.text('Prueba de D4G: los avisos funcionan'), findsOneWidget);
  });

  testWidgets('el buscador encuentra notas, tareas y compras', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.services.notes.add('Receta de cafe helado');
    await app.services.todos.add('Comprar Café');
    await app.services.todos.add('Otra cosa');
    await app.services.ledger.saveExpense(
      Expense(
        category: ExpenseCategory.shop,
        place: 'Rincon Pan',
        date: DateTime(2025, 3, 4),
        items: const [ExpenseItem(name: 'Café molido', cost: 5200)],
      ),
    );
    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'café');
    await tester.pumpAndSettle();
    expect(find.text('Receta de cafe helado'), findsOneWidget);
    expect(find.text('Comprar Café'), findsOneWidget);
    expect(find.text('Otra cosa'), findsNothing);

    await app.tapText('Comprar Café');
    await app.enter('Tarea', 'Comprar te');
    await app.tapText('Guardar');
    expect(find.text('Comprar Café'), findsNothing);

    await tester.enterText(find.byType(TextField), 'rincon molido');
    await tester.pumpAndSettle();
    await app.tapText('Café molido');
    expect(find.text('Gastos globales'), findsOneWidget);
    expect(find.textContaining('arzo 2025'), findsOneWidget);

    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nada de esto');
    await tester.pumpAndSettle();
    expect(find.text('No hay resultados'), findsOneWidget);
  });

  testWidgets('el resumen y las tareas olvidadas se configuran', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Ajustes');
    await app.tapText('Los lunes');
    await app.tapText('Preguntar por tareas olvidadas');
    expect(await app.services.settings.read('summary'), 'weekly');
    expect(await app.services.settings.read('stale_tasks'), 'off');
    expect(find.text('Hora del resumen'), findsOneWidget);
    await app.tapText('Nunca');
    expect(find.text('Hora del resumen'), findsNothing);
  });

  testWidgets('cada cuenta abre su forma de pago', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.open('Pagos del mes');
    await app.tapText('Arriendo');
    await app.tapText('Ir a pagar Arriendo');
    expect(app.openedPayments, [
      'Arriendo https://backoffice.assetplan.cl/login',
    ]);
    expect(find.text('Comprobante.pdf'), findsOneWidget);
    await tester.tap(find.byTooltip('Editar pago'));
    await tester.pumpAndSettle();
    await app.enter('Enlace de pago (opcional)', 'http://inseguro.cl');
    await app.tapText('Guardar');
    expect(find.text('Debe ser una direccion https'), findsOneWidget);
    await app.enter('Enlace de pago (opcional)', 'pagos.cl/arriendo');
    await app.tapText('Guardar');
    await app.tapText('Ir a pagar Arriendo');
    expect(app.openedPayments.last, 'Arriendo https://pagos.cl/arriendo');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await app.tapText('Gastos Comunes');
    expect(find.textContaining('Ir a pagar'), findsNothing);
    await app.tapText('Abrir Mi Banco');
    expect(app.bankOpened, 1);
  });

  testWidgets('una suscripcion se confirma con un toque y va al grafico', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    final bills = app.services.bills;
    final month = Month.of(DateTime.now());
    final last = (await bills.getMonth(
      month.previous,
    )).firstWhere((bill) => bill.name == 'Spotify');
    await bills.save(
      last.copyWith(
        paid: true,
        amount: 5900,
        paidOn: last.dueDate,
        receipt: null,
      ),
    );
    await app.open('Pagos del mes');
    await tester.scrollUntilVisible(
      find.text('Confirmar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Suscripciones'), findsOneWidget);
    expect(find.text(r'¿Se cobro $5 900?'), findsOneWidget);
    await app.tapText('Confirmar');
    expect(find.text('Confirmar'), findsNothing);
    final saved = (await bills.getMonth(
      month,
    )).firstWhere((bill) => bill.name == 'Spotify');
    expect(saved.amount, 5900);
    expect(saved.paidOn, saved.dueDate);

    await tester.scrollUntilVisible(
      find.text('Ver estadisticas'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await app.tapText('Ver estadisticas');
    expect(find.byType(MonthChart), findsOneWidget);
    expect(find.text('${month.label}, mes en curso'), findsOneWidget);
    await tester.tapAt(
      tester.getTopLeft(find.byType(MonthChart)) + const Offset(60, 80),
    );
    await tester.pumpAndSettle();
    expect(find.text('${month.label}, mes en curso'), findsNothing);
    await app.tapText('Cuentas');
    expect(find.text('Sin pagos registrados en este periodo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
