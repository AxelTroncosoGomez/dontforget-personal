import 'package:flutter/material.dart';

import '../../../data/services/receipt_store.dart';
import '../../../domain/models/bill.dart';
import '../../../domain/models/month.dart';
import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/month_bar.dart';
import '../../core/widgets/notice.dart';
import 'bill_form_page.dart';
import 'bills_view_model.dart';

class BillsPage extends StatefulWidget {
  const BillsPage({
    super.key,
    required this.viewModel,
    required this.receiptStore,
  });

  final BillsViewModel viewModel;
  final ReceiptStore receiptStore;

  @override
  State<BillsPage> createState() => _BillsPageState();
}

class _BillsPageState extends State<BillsPage> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  void _open(Bill bill) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BillFormPage(
          bill: bill,
          receiptStore: widget.receiptStore,
          onSave: widget.viewModel.save,
          onRename: widget.viewModel.rename,
          onRemove: widget.viewModel.remove,
        ),
      ),
    );
  }

  Future<void> _add() async {
    final name = await askName(
      context,
      title: 'Agregar pago',
      label: 'Nombre',
      action: 'Agregar',
    );
    if (name == null) {
      return;
    }
    var message = 'No se pudo agregar el pago.';
    try {
      if (await widget.viewModel.add(name)) {
        return;
      }
      message = 'Ya tienes un pago con ese nombre.';
    } catch (error) {
      debugPrint('could not add the bill: $error');
    }
    if (mounted) {
      showMessage(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final earlier = viewModel.earlierUnpaid
            .where((bill) => bill.month != viewModel.month)
            .toList();
        return Scrollbar(
          child: ListView(
            padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
            children: [
              MonthBar(month: viewModel.month, onChanged: viewModel.showMonth),
              if (viewModel.failed)
                Notice(
                  text: 'No se pudieron cargar los pagos.',
                  isError: true,
                  actionLabel: 'Reintentar',
                  onAction: viewModel.load,
                ),
              if (earlier.isNotEmpty)
                Notice(
                  text: _earlierText(earlier),
                  actionLabel: 'Ver',
                  onAction: () => viewModel.showMonth(earlier.first.month),
                ),
              if (viewModel.hasLoaded) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.pagePadding,
                    16,
                    AppTheme.pagePadding,
                    20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatClp(viewModel.paidTotal),
                        style: theme.textTheme.displaySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${viewModel.paidCount} de '
                        '${viewModel.bills.length} pagados',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                for (final bill in viewModel.bills) ...[
                  _BillTile(
                    bill: bill,
                    status: viewModel.statusOf(bill),
                    today: viewModel.today,
                    onTap: () => _open(bill),
                  ),
                  const Divider(),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _add,
                      icon: const Icon(Icons.add),
                      label: const Text('Agregar pago'),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _earlierText(List<Bill> bills) {
    final Month month = bills.first.month;
    final overdue = bills
        .where((b) => widget.viewModel.statusOf(b) == BillStatus.overdue)
        .length;
    if (overdue > 0) {
      return overdue == 1
          ? '1 pago atrasado desde ${month.shortLabel}'
          : '$overdue pagos atrasados desde ${month.shortLabel}';
    }
    return bills.length == 1
        ? '1 pago de ${month.shortLabel} vence hoy'
        : '${bills.length} pagos de ${month.shortLabel} vencen hoy';
  }
}

class _BillTile extends StatelessWidget {
  const _BillTile({
    required this.bill,
    required this.status,
    required this.today,
    required this.onTap,
  });

  final Bill bill;
  final BillStatus status;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, color, text) = switch (status) {
      BillStatus.paid => (
        Icons.check_circle,
        scheme.primary,
        'Pagado el ${bill.paidOn!.dayAndMonth}',
      ),
      BillStatus.pending => (
        Icons.radio_button_unchecked,
        StatusColors.of(context).pending,
        DateUtils.isSameDay(bill.dueDate, today)
            ? 'Pendiente, vence hoy'
            : 'Pendiente, vence el ${bill.dueDate.dayAndMonth}',
      ),
      BillStatus.overdue => (
        Icons.error,
        scheme.error,
        'Atrasado desde el ${bill.dueDate.dayAndMonth}',
      ),
      BillStatus.untracked => (
        Icons.remove_circle_outline,
        scheme.onSurfaceVariant,
        'Sin registro',
      ),
    };
    return ListTile(
      onTap: onTap,
      minTileHeight: 72,
      leading: Icon(icon, color: color),
      title: Text(bill.name, style: theme.textTheme.titleMedium),
      subtitle: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(color: color),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (bill.receipt != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Icon(
                Icons.attach_file,
                size: 18,
                color: scheme.onSurfaceVariant,
                semanticLabel: 'Con comprobante',
              ),
            ),
          if (bill.amount case final amount?)
            Text(
              formatClp(amount),
              style: theme.textTheme.titleMedium?.copyWith(
                fontFeatures: tabularFigures,
              ),
            )
          else
            const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
