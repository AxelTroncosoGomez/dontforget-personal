import 'package:flutter/material.dart';

import '../../../app_services.dart';
import '../../../domain/models/month.dart';
import '../../../domain/models/search_entry.dart';
import '../bills/bill_stats_page.dart';
import '../bills/bills_page.dart';
import '../bills/bills_view_model.dart';
import '../calls/calls_page.dart';
import '../calls/calls_view_model.dart';
import '../clock/clock_page.dart';
import '../clock/clock_view_model.dart';
import '../home/home_page.dart';
import '../ledger/ledger_page.dart';
import '../ledger/ledger_view_model.dart';
import '../notes/note_form_page.dart';
import '../notes/notes_page.dart';
import '../notes/notes_view_model.dart';
import '../reminders/reminder_form_page.dart';
import '../reminders/reminder_setup_page.dart';
import '../reminders/reminders_page.dart';
import '../reminders/reminders_view_model.dart';
import '../search/search_page.dart';
import '../settings/settings_page.dart';
import '../settings/settings_view_model.dart';
import '../todo/todo_form_page.dart';
import '../todo/todo_page.dart';
import '../todo/todo_view_model.dart';
import 'section.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.services});

  final AppServices services;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  late final _calls = CallsViewModel(widget.services.callBlocking);
  late final _todos = TodoViewModel(widget.services.todos);
  late final _bills = BillsViewModel(
    widget.services.bills,
    widget.services.notifications,
  );
  late final _ledger = LedgerViewModel(widget.services.ledger);
  late final _clock = ClockViewModel(widget.services.clock);
  late final _notes = NotesViewModel(widget.services.notes);
  late final _reminders = RemindersViewModel(
    widget.services.reminders,
    widget.services.settings,
    widget.services.notifications,
  );
  late final _settings = SettingsViewModel(
    widget.services.settings,
    widget.services.notifications,
  );

  Section _section = Section.home;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startNotifications();
    _openRequestedSection();
  }

  @override
  void dispose() {
    widget.services.notifications.listen(null);
    WidgetsBinding.instance.removeObserver(this);
    _calls.dispose();
    _todos.dispose();
    _bills.dispose();
    _ledger.dispose();
    _clock.dispose();
    _notes.dispose();
    _reminders.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    // Permissions, calls and the date may have changed meanwhile.
    _calls.load();
    _bills.load();
    _ledger.load();
    _clock.refresh();
    _settings.load();
    // Syncing first lets the page report a reminder that arrived late.
    widget.services.notifications.sync().then((_) => _reminders.load());
    _openRequestedSection();
  }

  Future<void> _startNotifications() async {
    final notifications = widget.services.notifications
      ..listen(() {
        _reminders.load();
        _todos.load();
      });
    await notifications.request();
    // The phone side needs the database created or upgraded first.
    await _reminders.load();
    await notifications.sync();
    if (mounted) {
      await _reminders.load();
    }
  }

  Future<void> _openRequestedSection() async {
    final name = await widget.services.notifications.takeOpenRequest();
    final section = Section.values.asNameMap()[name];
    if (section != null && mounted) {
      Navigator.popUntil(context, (route) => route.isFirst);
      setState(() => _section = section);
    }
  }

  void _select(Section section) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _section = section);
    _scaffoldKey.currentState?.closeDrawer();
  }

  void _search() {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SearchPage(
          repository: widget.services.search,
          onOpen: _openSearchEntry,
        ),
      ),
    );
  }

  Future<void> _openSearchEntry(SearchEntry entry) async {
    final Widget page;
    switch (entry) {
      case NoteEntry(:final note):
        page = NoteFormPage(
          note: note,
          onSave: (text) => _notes.update(note, text),
          onDelete: () => _notes.delete(note),
        );
      case TodoEntry(:final item):
        page = TodoFormPage(
          item: item,
          projects: _todos.projects,
          onSave: _todos.update,
        );
      case ReminderEntry(:final reminder):
        page = ReminderFormPage(initial: reminder, onSave: _reminders.save);
      case PurchaseEntry(:final date):
        Navigator.pop(context);
        _select(Section.ledger);
        return _ledger.showMonth(Month.of(date));
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: _section == Section.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _select(Section.home);
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          title: Text(_section.label),
          actions: [
            IconButton(
              tooltip: 'Buscar',
              onPressed: _search,
              icon: const Icon(Icons.search),
            ),
            const SizedBox(width: 8),
          ],
        ),
        drawer: NavigationDrawer(
          selectedIndex: _section.index,
          onDestinationSelected: (index) => _select(Section.values[index]),
          footer: _ThemeButton(
            onPressed: () => widget.services.theme.toggleFrom(theme.brightness),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 16, 16),
              child: Text('D4G', style: theme.textTheme.headlineSmall),
            ),
            for (final section in Section.values)
              NavigationDrawerDestination(
                icon: Icon(section.icon),
                selectedIcon: Icon(section.selectedIcon),
                label: Text(section.label),
              ),
          ],
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final receipts = widget.services.receipts;
    return switch (_section) {
      Section.home => HomePage(
        ledger: _ledger,
        bills: _bills,
        todos: _todos,
        calls: _calls,
        onOpen: _select,
      ),
      Section.ledger => LedgerPage(
        viewModel: _ledger,
        receiptStore: receipts,
        onSaveBill: _bills.save,
      ),
      Section.bills => BillsPage(
        viewModel: _bills,
        receiptStore: receipts,
        paymentBrowser: widget.services.paymentBrowser,
        bankApp: widget.services.bankApp,
        onOpenStats: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => BillStatsPage(
              bills: widget.services.bills,
              ledger: widget.services.ledger,
            ),
          ),
        ),
      ),
      Section.todo => TodoPage(viewModel: _todos),
      Section.notes => NotesPage(viewModel: _notes),
      Section.reminders => RemindersPage(viewModel: _reminders),
      Section.clock => ClockPage(viewModel: _clock),
      Section.calls => CallsPage(viewModel: _calls),
      Section.settings => SettingsPage(
        viewModel: _settings,
        onOpenReminderSetup: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ReminderSetupPage(viewModel: _reminders),
          ),
        ),
      ),
    };
  }
}

class _ThemeButton extends StatelessWidget {
  const _ThemeButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 24,
            ),
            label: Text(isDark ? 'Tema claro' : 'Tema oscuro'),
          ),
        ),
      ),
    );
  }
}
