import 'package:flutter/material.dart';

import '../../../app_services.dart';
import '../bills/bills_page.dart';
import '../bills/bills_view_model.dart';
import '../calls/calls_page.dart';
import '../calls/calls_view_model.dart';
import '../clock/clock_page.dart';
import '../clock/clock_view_model.dart';
import '../home/home_page.dart';
import '../ledger/ledger_page.dart';
import '../ledger/ledger_view_model.dart';
import '../reminders/reminders_page.dart';
import '../reminders/reminders_view_model.dart';
import '../settings/settings_page.dart';
import '../settings/settings_view_model.dart';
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
  late final _reminders = RemindersViewModel(
    widget.services.reminders,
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
    _reminders.load();
    _settings.load();
    widget.services.notifications.sync();
    _openRequestedSection();
  }

  Future<void> _startNotifications() async {
    final notifications = widget.services.notifications
      ..listen(_reminders.load);
    await notifications.request();
    // The phone side needs the database created or upgraded first.
    await _reminders.load();
    await notifications.sync();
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
        appBar: AppBar(title: Text(_section.label)),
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
      Section.bills => BillsPage(viewModel: _bills, receiptStore: receipts),
      Section.todo => TodoPage(viewModel: _todos),
      Section.reminders => RemindersPage(viewModel: _reminders),
      Section.clock => ClockPage(viewModel: _clock),
      Section.calls => CallsPage(viewModel: _calls),
      Section.settings => SettingsPage(viewModel: _settings),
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
