import 'package:dont4get/app_services.dart';
import 'package:dont4get/data/services/app_database.dart';
import 'package:dont4get/data/services/receipt_store.dart';
import 'package:dont4get/domain/models/bill.dart';
import 'package:dont4get/domain/models/receipt.dart';
import 'package:dont4get/main.dart';
import 'package:dont4get/ui/features/bills/payment_browser.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:web/web.dart' as web;

/// Local preview in a desktop browser, with its own data. Never shipped.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  final services = AppServices(
    database: AppDatabase(factory: databaseFactoryFfiWebNoWebWorker),
    paymentBrowser: const _NewTabBrowser(),
  );
  await services.theme.load();
  runApp(D4GApp(services: services));
}

/// Payment sites refuse to be embedded in another web page.
class _NewTabBrowser extends PaymentBrowser {
  const _NewTabBrowser();

  @override
  Future<void> open(
    BuildContext context,
    BillSetup setup, {
    required ReceiptStore store,
    required ValueChanged<Receipt> onReceipt,
  }) async {
    web.window.open('${setup.payUrl}', '_blank', 'noopener');
  }
}
