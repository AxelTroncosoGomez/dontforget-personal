import 'package:flutter/material.dart';

import '../../../data/services/receipt_store.dart';
import '../../../domain/models/bill.dart';
import '../../../domain/models/ledger.dart';
import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/month_bar.dart';
import '../../core/widgets/notice.dart';
import '../../core/widgets/receipt_viewer.dart';
import '../../core/widgets/section_title.dart';
import '../bills/bill_form_page.dart';
import 'expense_form_page.dart';
import 'income_dialog.dart';
import 'ledger_view_model.dart';

class LedgerPage extends StatefulWidget {
  const LedgerPage({
    super.key,
    required this.viewModel,
    required this.receiptStore,
    required this.onSaveBill,
  });

  final LedgerViewModel viewModel;
  final ReceiptStore receiptStore;
  final Future<void> Function(Bill bill) onSaveBill;

  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<LedgerPage> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  Future<void> _openIncome([Income? income]) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => IncomeDialog(
        initial: income,
        receiptStore: widget.receiptStore,
        onSave: widget.viewModel.saveIncome,
      ),
    );
  }

  Future<void> _openExpense([Expense? expense]) {
    return Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ExpenseFormPage(
          viewModel: widget.viewModel,
          receiptStore: widget.receiptStore,
          initial: expense,
        ),
      ),
    );
  }

  Future<void> _openBill(Bill bill) {
    return Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BillFormPage(
          bill: bill,
          receiptStore: widget.receiptStore,
          onSave: (updated) async {
            await widget.onSaveBill(updated);
            await widget.viewModel.load();
          },
        ),
      ),
    );
  }

  void _edit(LedgerEntry entry) {
    switch (entry) {
      case Income():
        _openIncome(entry);
      case Expense():
        _openExpense(entry);
      case BillPayment(:final bill):
        _openBill(bill);
    }
  }

  Future<void> _delete(LedgerEntry entry) async {
    final confirmed = await confirmDelete(
      context,
      title: entry is Income ? 'Eliminar ingreso' : 'Eliminar gasto',
      message:
          '${entry.title} ${formatClp(entry.delta.abs())}. '
          'Tu saldo se va a recalcular.',
    );
    if (!confirmed) {
      return;
    }
    try {
      switch (entry) {
        case Income():
          await widget.viewModel.deleteIncome(entry);
        case Expense():
          await widget.viewModel.deleteExpense(entry);
        case BillPayment():
          return;
      }
      if (entry.receipt case final receipt?) {
        await widget.receiptStore.delete(receipt);
      }
    } catch (error) {
      debugPrint('could not delete the entry: $error');
      if (mounted) {
        showMessage(context, 'No se pudo eliminar.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final rows = _rows(viewModel);
        return Scrollbar(
          child: ListView.builder(
            padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
            itemCount: rows.length,
            itemBuilder: (context, index) => rows[index],
          ),
        );
      },
    );
  }

  List<Widget> _rows(LedgerViewModel viewModel) {
    final rows = <Widget>[
      _Header(
        balance: viewModel.balance,
        onAddIncome: _openIncome,
        onAddExpense: _openExpense,
      ),
      const Divider(),
      const SizedBox(height: 8),
      MonthBar(month: viewModel.month, onChanged: viewModel.showMonth),
      if (viewModel.failed)
        Notice(
          text: 'No se pudieron cargar los movimientos.',
          isError: true,
          actionLabel: 'Reintentar',
          onAction: viewModel.load,
        ),
    ];
    if (!viewModel.hasLoaded) {
      return rows;
    }
    if (viewModel.entries.isEmpty) {
      return rows..add(const _EmptyMonth());
    }
    rows.add(
      _MonthTotals(income: viewModel.monthIncome, spent: viewModel.monthSpent),
    );
    DateTime? day;
    for (final entry in viewModel.entries) {
      if (entry.date != day) {
        day = entry.date;
        rows.add(SectionTitle(entry.date.relativeDay(viewModel.today)));
      }
      rows
        ..add(
          _EntryTile(
            entry: entry,
            onEdit: () => _edit(entry),
            onOpenReceipt: switch (entry.receipt) {
              final receipt? => () => showReceipt(
                context,
                widget.receiptStore,
                receipt,
              ),
              null => null,
            },
            onDelete: entry is BillPayment ? null : () => _delete(entry),
          ),
        )
        ..add(const Divider());
    }
    return rows;
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.balance,
    required this.onAddIncome,
    required this.onAddExpense,
  });

  final int balance;
  final VoidCallback onAddIncome;
  final VoidCallback onAddExpense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.pagePadding,
        20,
        AppTheme.pagePadding,
        24,
      ),
      child: Column(
        children: [
          Text(
            'Saldo',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatClp(balance),
              style: theme.textTheme.displayMedium?.copyWith(
                color: balance < 0 ? theme.colorScheme.error : null,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onAddIncome,
                  icon: const Icon(Icons.add),
                  label: const Text('Ingreso'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAddExpense,
                  icon: const Icon(Icons.remove),
                  label: const Text('Gasto'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthTotals extends StatelessWidget {
  const _MonthTotals({required this.income, required this.spent});

  final int income;
  final int spent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget total(String label, int amount, Color color) => Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            formatSignedClp(amount),
            style: theme.textTheme.titleMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.pagePadding,
        8,
        AppTheme.pagePadding,
        0,
      ),
      child: Row(
        children: [
          total('Ingresos', income, theme.colorScheme.primary),
          total('Gastos', -spent, theme.colorScheme.error),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.entry,
    required this.onEdit,
    required this.onDelete,
    required this.onOpenReceipt,
  });

  final LedgerEntry entry;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onOpenReceipt;

  String get _detail => switch (entry) {
    Income(:final receipt) =>
      receipt == null ? 'Sin comprobante' : 'Con comprobante',
    Expense(:final items) => items.map((item) => item.name).join(', '),
    BillPayment(:final bill) => 'Pago de ${bill.month.shortLabel}',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isIncome = entry is Income;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatSignedClp(entry.delta),
                      maxLines: 1,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: isIncome ? scheme.primary : scheme.error,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ],
                ),
                Text(
                  _detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (onOpenReceipt != null)
            IconButton(
              tooltip: 'Ver archivo',
              onPressed: onOpenReceipt,
              icon: const Icon(Icons.attach_file),
            ),
          IconButton(
            tooltip: 'Editar',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Eliminar',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _EmptyMonth extends StatelessWidget {
  const _EmptyMonth();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Text('Sin movimientos este mes', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Registra tu sueldo o tu primer gasto arriba.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
