import 'dart:io';

import 'package:dont4get/app_services.dart';
import 'package:dont4get/data/services/app_database.dart';
import 'package:dont4get/data/services/receipt_store.dart';
import 'package:dont4get/domain/models/bill.dart';
import 'package:dont4get/domain/models/receipt.dart';
import 'package:dont4get/main.dart';
import 'package:dont4get/ui/features/bills/payment_browser.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Layout checks need the real font; the test default is much wider.
Future<void> setUpApp() async {
  sqfliteFfiInit();
  final loader = FontLoader('IBMPlexSans');
  for (final weight in ['Regular', 'Medium', 'SemiBold']) {
    final bytes = File('assets/fonts/IBMPlexSans-$weight.ttf').readAsBytes();
    loader.addFont(bytes.then(ByteData.sublistView));
  }
  await loader.load();
}

/// Runs the real app over its own database and a simulated phone.
class AppHarness {
  AppHarness(this.tester);

  final WidgetTester tester;
  late final _database = AppDatabase(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
  );
  late final services = AppServices(
    database: _database,
    paymentBrowser: _FakeBrowser(openedPayments),
  );
  final openedPayments = <String>[];

  bool roleHeld = false;
  List<dynamic> rules = [
    {'type': 'prefix', 'pattern': '+56 600 723'},
  ];
  List<Map<String, Object?>> history = [];
  Map<String, Object?> clock = {'canShowBubble': true};
  String? openRequest;
  bool notificationsEnabled = true;
  int syncs = 0;
  int bankOpened = 0;
  Map<String, Object?> background = {};
  final openedSettings = <String>[];
  final deletedReceipts = <Object?>[];

  Future<void> start() async {
    tester.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    _mock('dontforget/call_blocking', _onCalls);
    _mock('dontforget/clock', _onClock);
    _mock('dontforget/receipts', _onReceipts);
    _mock('dontforget/notifications', _onNotifications);
    _mock('dontforget/apps', (_) async {
      bankOpened++;
      return true;
    });
    await _clearDatabase();
    await tester.pumpWidget(D4GApp(services: services));
    await tester.pumpAndSettle();
  }

  // Tests in one file share the in-memory database.
  Future<void> _clearDatabase() async {
    final db = await _database.open();
    for (final table in [
      AppDatabase.todosTable,
      AppDatabase.billPaymentsTable,
      AppDatabase.incomesTable,
      AppDatabase.expensesTable,
      AppDatabase.expenseItemsTable,
      AppDatabase.remindersTable,
      AppDatabase.notesTable,
    ]) {
      await db.delete(table);
    }
    await db.update(AppDatabase.billsTable, {'active': 1});
    await db.delete(
      AppDatabase.settingsTable,
      where:
          "key LIKE 'bill_alerts%' OR key IN "
          "('reminders_tested', 'summary', 'stale_tasks', 'digest_time')",
    );
  }

  Future<void> open(String section) async {
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDrawer),
        matching: find.text(section),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The last jump shows on the next frame, so a tap needs it settled.
  Future<void> scrollTo(Finder finder, {bool up = false}) async {
    await tester.scrollUntilVisible(
      finder,
      up ? -200 : 200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(String text) async {
    await tester.tap(
      find.ancestor(
        of: find.text(text),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> enter(String label, String text, {int at = 0}) async {
    await tester.enterText(find.widgetWithText(TextField, label).at(at), text);
    await tester.pumpAndSettle();
  }

  void _mock(String name, Future<Object?> Function(MethodCall) handler) {
    final channel = MethodChannel(name);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, handler);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  Future<Object?> _onCalls(MethodCall call) async {
    switch (call.method) {
      case 'isRoleHeld':
        return roleHeld;
      case 'requestRole':
        roleHeld = true;
      case 'getRules':
        return rules;
      case 'saveRules':
        rules = call.arguments as List<dynamic>;
      case 'getHistory':
        return history;
      case 'testNumber':
        return {
          'blocked': true,
          'matchedType': 'prefix',
          'matchedPattern': '+56 600 723',
        };
    }
    return null;
  }

  Future<Object?> _onClock(MethodCall call) async {
    switch (call.method) {
      case 'startTimer':
        clock = {
          ...clock,
          'timerStatus': 'RUNNING',
          'timerTotal': call.arguments,
          'timerRemaining': call.arguments,
        };
      case 'pauseTimer':
        clock = {...clock, 'timerStatus': 'PAUSED'};
      case 'resetTimer':
        clock = {...clock, 'timerStatus': 'IDLE'};
      case 'startStopwatch':
        clock = {...clock, 'stopwatchStatus': 'RUNNING'};
      case 'pauseStopwatch':
        clock = {
          ...clock,
          'stopwatchStatus': 'PAUSED',
          'stopwatchElapsed': 65400,
        };
    }
    return clock;
  }

  Future<Object?> _onNotifications(MethodCall call) async {
    switch (call.method) {
      case 'sync':
        syncs++;
      case 'background':
        return background;
      case 'openAutostart' || 'requestBattery' || 'openAppDetails':
        openedSettings.add(call.method);
      case 'clearLate':
        background = {...background, 'late': false};
      case 'areEnabled':
        return notificationsEnabled;
      case 'takeOpenRequest':
        final requested = openRequest;
        openRequest = null;
        return requested;
    }
    return null;
  }

  Future<Object?> _onReceipts(MethodCall call) async {
    switch (call.method) {
      case 'pick':
        return {'file': 'copy.pdf', 'name': 'liquidacion.pdf'};
      case 'describe':
        return {'path': 'unused', 'isPdf': true, 'pages': 2};
      case 'renderPage':
        return File('test/support/page.png').readAsBytesSync();
      case 'open':
        return true;
      case 'delete':
        deletedReceipts.add(call.arguments);
    }
    return null;
  }
}

class _FakeBrowser extends PaymentBrowser {
  const _FakeBrowser(this.opened);

  final List<String> opened;

  @override
  Future<void> open(
    BuildContext context,
    BillSetup setup, {
    required ReceiptStore store,
    required ValueChanged<Receipt> onReceipt,
  }) async {
    opened.add('${setup.name} ${setup.payUrl}');
    onReceipt(const Receipt(file: 'site.pdf', name: 'Comprobante.pdf'));
  }
}
