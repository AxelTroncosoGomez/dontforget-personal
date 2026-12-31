import 'dart:io';

import 'package:dont4get/app_services.dart';
import 'package:dont4get/data/services/app_database.dart';
import 'package:dont4get/main.dart';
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
  late final services = AppServices(database: _database);

  bool roleHeld = false;
  List<dynamic> rules = [
    {'type': 'prefix', 'pattern': '+56 600 723'},
  ];
  List<Map<String, Object?>> history = [];
  Map<String, Object?> clock = {'canShowBubble': true};
  bool openClock = false;
  final deletedReceipts = <Object?>[];

  Future<void> start() async {
    tester.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    _mock('dontforget/call_blocking', _onCalls);
    _mock('dontforget/clock', _onClock);
    _mock('dontforget/receipts', _onReceipts);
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
    ]) {
      await db.delete(table);
    }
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
      case 'takeOpenRequest':
        final requested = openClock;
        openClock = false;
        return requested;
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

  Future<Object?> _onReceipts(MethodCall call) async {
    switch (call.method) {
      case 'pick':
        return {'file': 'copy.pdf', 'name': 'liquidacion.pdf'};
      case 'open':
        return true;
      case 'delete':
        deletedReceipts.add(call.arguments);
    }
    return null;
  }
}
