import 'package:flutter/material.dart';

import '../../../data/services/bank_app.dart';
import '../../../data/services/receipt_store.dart';
import '../../../domain/models/bill.dart';
import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/form_action_bar.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/receipt_field.dart';
import 'bill_setup_page.dart';
import 'payment_browser.dart';

class BillFormPage extends StatefulWidget {
  const BillFormPage({
    super.key,
    required this.bill,
    required this.receiptStore,
    required this.onSave,
    this.onConfigure,
    this.onRemove,
    this.paymentBrowser,
    this.bankApp,
  });

  final Bill bill;
  final ReceiptStore receiptStore;
  final Future<void> Function(Bill bill) onSave;

  /// Returns false when the name is taken.
  final Future<bool> Function(Bill bill, BillSetup setup)? onConfigure;
  final Future<void> Function(Bill bill)? onRemove;

  /// Without it, the bill can only be registered.
  final PaymentBrowser? paymentBrowser;
  final BankApp? bankApp;

  @override
  State<BillFormPage> createState() => _BillFormPageState();
}

class _BillFormPageState extends State<BillFormPage> {
  late final _amount = TextEditingController(
    text: switch (widget.bill.amount ?? _expectedAmount) {
      null => '',
      final amount => groupThousands('$amount'),
    },
  );

  /// A subscription usually costs the same as last time.
  int? get _expectedAmount =>
      widget.bill.setup.isSubscription ? widget.bill.lastAmount : null;

  late final _receipt = ReceiptDraft(widget.receiptStore, widget.bill.receipt);
  // Opening an unpaid bill is nearly always to register its payment.
  bool _paid = true;
  late DateTime _paidOn = widget.bill.paidOn ?? _defaultPaidOn;

  // Old months filled in later belong to their own date, not to today.
  DateTime get _defaultPaidOn {
    final today = DateTime.now();
    final bill = widget.bill;
    final usesDueDate =
        bill.setup.isSubscription ||
        bill.statusOn(today) == BillStatus.untracked;
    return usesDueDate && bill.dueDate.isBefore(today) ? bill.dueDate : today;
  }

  String? _amountError;
  bool _saving = false;
  late Bill _bill = widget.bill;

  @override
  void dispose() {
    _amount.dispose();
    _receipt.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseClp(_amount.text);
    if (_paid && (amount == null || amount == 0)) {
      setState(() => _amountError = 'Ingresa el monto pagado');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(
        widget.bill.copyWith(
          paid: _paid,
          amount: amount,
          paidOn: _paid ? _paidOn : null,
          receipt: _receipt.value,
        ),
      );
      _receipt.markSaved();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (error) {
      debugPrint('could not save the bill: $error');
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'No se pudo guardar el pago.');
      }
    }
  }

  Future<void> _edit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final setup = await Navigator.push(
      context,
      MaterialPageRoute<BillSetup>(
        builder: (_) => BillSetupPage(
          initial: _bill.setup,
          onSave: (setup) => widget.onConfigure!(widget.bill, setup),
        ),
      ),
    );
    if (setup != null && mounted) {
      setState(() => _bill = _bill.withSetup(setup));
    }
  }

  Future<void> _openBank() async {
    final opened = await widget.bankApp!.open();
    if (!opened && mounted) {
      showMessage(context, 'No se pudo abrir ${BankApp.name}.');
    }
  }

  Future<void> _remove() async {
    final confirmed = await confirmDelete(
      context,
      title: 'Quitar ${_bill.name}',
      message: 'No se pedira mas. Los pagos ya hechos se conservan.',
      action: 'Quitar',
    );
    if (!confirmed) {
      return;
    }
    try {
      await widget.onRemove!(widget.bill);
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (error) {
      debugPrint('could not remove the bill: $error');
      if (mounted) {
        showMessage(context, 'No se pudo quitar el pago.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bill = _bill;
    final setup = bill.setup;
    final isSubscription = setup.isSubscription;
    return Scaffold(
      appBar: AppBar(
        title: Text(_bill.name),
        actions: [
          if (widget.onConfigure != null)
            IconButton(
              tooltip: 'Editar pago',
              onPressed: _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
          if (widget.onRemove != null)
            IconButton(
              tooltip: 'Quitar pago',
              onPressed: _remove,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Scrollbar(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppTheme.pagePadding),
          children: [
            Text(bill.month.label, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              isSubscription
                  ? 'Se cobra el ${bill.dueDate.dayAndMonth}'
                        '${setup.method == null ? '' : ', ${setup.method!.label.toLowerCase()}'}'
                  : 'Vence el ${bill.dueDate.dayAndMonth}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (widget.paymentBrowser != null &&
                !isSubscription &&
                setup.payUrl != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  widget.paymentBrowser!.open(
                    context,
                    setup,
                    store: widget.receiptStore,
                    onReceipt: _receipt.replace,
                  );
                },
                icon: const Icon(Icons.open_in_browser),
                label: Text('Ir a pagar ${_bill.name}'),
              ),
            ],
            if (widget.bankApp != null &&
                (isSubscription || setup.usesBank)) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _openBank,
                icon: const Icon(Icons.account_balance_outlined),
                label: const Text('Abrir ${BankApp.name}'),
              ),
            ],
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pagado'),
              subtitle: const Text('Se descuenta de tu saldo'),
              value: _paid,
              onChanged: (value) => setState(() {
                _paid = value;
                _amountError = null;
              }),
            ),
            const SizedBox(height: 16),
            MoneyField(
              controller: _amount,
              label: _paid ? 'Monto pagado' : 'Monto por pagar',
              autofocus: _amount.text.isEmpty,
              errorText: _amountError,
              onChanged: (_) {
                if (_amountError != null) {
                  setState(() => _amountError = null);
                }
              },
            ),
            if (_paid) ...[
              const SizedBox(height: 16),
              DateField(
                label: 'Fecha de pago',
                value: _paidOn,
                onChanged: (value) => setState(() => _paidOn = value),
              ),
            ],
            const SizedBox(height: 16),
            ReceiptField(draft: _receipt),
          ],
        ),
      ),
      bottomNavigationBar: FormActionBar(
        child: FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Guardar'),
        ),
      ),
    );
  }
}
