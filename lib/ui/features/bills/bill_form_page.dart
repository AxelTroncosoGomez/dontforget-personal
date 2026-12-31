import 'package:flutter/material.dart';

import '../../../data/services/receipt_store.dart';
import '../../../domain/models/bill.dart';
import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/form_action_bar.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/receipt_field.dart';

class BillFormPage extends StatefulWidget {
  const BillFormPage({
    super.key,
    required this.bill,
    required this.receiptStore,
    required this.onSave,
  });

  final Bill bill;
  final ReceiptStore receiptStore;
  final Future<void> Function(Bill bill) onSave;

  @override
  State<BillFormPage> createState() => _BillFormPageState();
}

class _BillFormPageState extends State<BillFormPage> {
  late final _amount = TextEditingController(
    text: widget.bill.amount == null
        ? ''
        : groupThousands('${widget.bill.amount}'),
  );
  late final _receipt = ReceiptDraft(widget.receiptStore, widget.bill.receipt);
  // Opening an unpaid bill is nearly always to register its payment.
  bool _paid = true;
  late DateTime _paidOn = widget.bill.paidOn ?? DateTime.now();
  String? _amountError;
  bool _saving = false;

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bill = widget.bill;
    return Scaffold(
      appBar: AppBar(title: Text(bill.name)),
      body: Scrollbar(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppTheme.pagePadding),
          children: [
            Text(bill.month.label, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Vence el ${bill.dueDate.dayAndMonth}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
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
              autofocus: bill.amount == null,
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
