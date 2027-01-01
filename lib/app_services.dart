import 'data/repositories/bills_repository.dart';
import 'data/repositories/ledger_repository.dart';
import 'data/repositories/notes_repository.dart';
import 'data/repositories/reminders_repository.dart';
import 'data/repositories/search_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/todo_repository.dart';
import 'data/services/app_database.dart';
import 'data/services/bank_app.dart';
import 'data/services/call_blocking.dart';
import 'data/services/clock_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/receipt_store.dart';
import 'ui/core/theme/theme_controller.dart';
import 'ui/features/bills/payment_browser.dart';

/// Everything the UI depends on. Tests replace individual pieces.
class AppServices {
  AppServices({
    AppDatabase? database,
    CallBlocking? callBlocking,
    TodoRepository? todos,
    BillsRepository? bills,
    LedgerRepository? ledger,
    ClockService? clock,
    ReceiptStore? receipts,
    PaymentBrowser paymentBrowser = const PaymentBrowser(),
  }) : this._(
         database ?? AppDatabase(),
         callBlocking,
         todos,
         bills,
         ledger,
         clock,
         receipts,
         paymentBrowser,
       );

  AppServices._(
    AppDatabase database,
    CallBlocking? callBlocking,
    TodoRepository? todos,
    BillsRepository? bills,
    LedgerRepository? ledger,
    ClockService? clock,
    ReceiptStore? receipts,
    this.paymentBrowser,
  ) : callBlocking = callBlocking ?? CallBlocking(),
      todos = todos ?? TodoRepository(database),
      bills = bills ?? BillsRepository(database),
      ledger = ledger ?? LedgerRepository(database),
      clock = clock ?? ClockService(),
      receipts = receipts ?? const ReceiptStore(),
      notes = NotesRepository(database),
      reminders = RemindersRepository(database),
      search = SearchRepository(database),
      settings = SettingsRepository(database),
      notifications = NotificationService(),
      theme = ThemeController(SettingsRepository(database));

  final CallBlocking callBlocking;
  final TodoRepository todos;
  final BillsRepository bills;
  final LedgerRepository ledger;
  final ClockService clock;
  final ReceiptStore receipts;
  final PaymentBrowser paymentBrowser;
  final BankApp bankApp = const BankApp();
  final NotesRepository notes;
  final RemindersRepository reminders;
  final SearchRepository search;
  final SettingsRepository settings;
  final NotificationService notifications;
  final ThemeController theme;
}
