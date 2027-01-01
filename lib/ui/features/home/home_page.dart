import 'package:flutter/material.dart';

import '../../../domain/models/bill.dart';
import '../../core/format/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../bills/bills_view_model.dart';
import '../calls/calls_view_model.dart';
import '../ledger/ledger_view_model.dart';
import '../shell/section.dart';
import '../todo/todo_view_model.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.ledger,
    required this.bills,
    required this.todos,
    required this.calls,
    required this.onOpen,
  });

  final LedgerViewModel ledger;
  final BillsViewModel bills;
  final TodoViewModel todos;
  final CallsViewModel calls;
  final ValueChanged<Section> onOpen;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    widget.ledger.load();
    widget.bills.load();
    widget.todos.load();
    widget.calls.load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.ledger,
        widget.bills,
        widget.todos,
        widget.calls,
      ]),
      builder: (context, _) {
        final (billsText, billsColor) = _billsSummary(context);
        final pendingTodos = widget.todos.todos
            .where((todo) => !todo.completed)
            .length;
        final ruleCount = widget.calls.rules.length;
        return ListView(
          padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
          children: [
            InkWell(
              onTap: () => widget.onOpen(Section.ledger),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pagePadding,
                  20,
                  AppTheme.pagePadding,
                  28,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saldo',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.ledger.hasLoaded
                            ? formatClp(widget.ledger.balance)
                            : '-',
                        style: theme.textTheme.displayMedium?.copyWith(
                          color: widget.ledger.balance < 0
                              ? scheme.error
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(),
            _SummaryTile(
              title: 'Pagos',
              text: billsText,
              color: billsColor,
              onTap: () => widget.onOpen(Section.bills),
            ),
            _SummaryTile(
              title: 'Tareas',
              text: pendingTodos == 0
                  ? 'Nada pendiente'
                  : pendingTodos == 1
                  ? '1 pendiente'
                  : '$pendingTodos pendientes',
              onTap: () => widget.onOpen(Section.todo),
            ),
            _SummaryTile(
              title: 'Bloqueo de llamadas',
              text: widget.calls.active
                  ? ruleCount == 1
                        ? 'Activado, 1 regla'
                        : 'Activado, $ruleCount reglas'
                  : 'Desactivado',
              onTap: () => widget.onOpen(Section.calls),
            ),
          ],
        );
      },
    );
  }

  (String, Color?) _billsSummary(BuildContext context) {
    final viewModel = widget.bills;
    if (!viewModel.hasLoaded) {
      return ('-', null);
    }
    final overdue = viewModel.earlierCount(BillStatus.overdue);
    if (overdue > 0) {
      return (
        overdue == 1 ? '1 pago atrasado' : '$overdue pagos atrasados',
        Theme.of(context).colorScheme.error,
      );
    }
    final dueToday = viewModel.earlierCount(BillStatus.pending);
    if (dueToday > 0) {
      return (
        dueToday == 1 ? '1 pago vence hoy' : '$dueToday pagos vencen hoy',
        StatusColors.of(context).pending,
      );
    }
    final charges = viewModel.chargesToConfirm;
    if (charges > 0) {
      return (
        charges == 1
            ? '1 cobro por confirmar'
            : '$charges cobros por confirmar',
        StatusColors.of(context).pending,
      );
    }
    return (
      '${viewModel.paidCount} de ${viewModel.bills.length} pagados',
      null,
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.title,
    required this.text,
    required this.onTap,
    this.color,
  });

  final String title;
  final String text;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        ListTile(
          minTileHeight: 72,
          onTap: onTap,
          title: Text(title, style: theme.textTheme.titleMedium),
          subtitle: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: color ?? theme.colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
        ),
        const Divider(),
      ],
    );
  }
}
