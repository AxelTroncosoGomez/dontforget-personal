import 'package:flutter/material.dart';

import '../../../data/services/receipt_store.dart';
import '../../../domain/models/ledger.dart';
import '../../core/format/money.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/receipt_field.dart';

class IncomeDialog extends StatefulWidget {
  const IncomeDialog({
    super.key,
    this.initial,
    required this.receiptStore,
    required this.onSave,
  });

  final Income? initial;
  final ReceiptStore receiptStore;
  final Future<void> Function(Income income) onSave;

  @override
  State<IncomeDialog> createState() => _IncomeDialogState();
}

class _IncomeDialogState extends State<IncomeDialog> {
  late final _amount = TextEditingController(
    text: widget.initial == null
        ? ''
        : groupThousands('${widget.initial!.amount}'),
  );
  late final _receipt = ReceiptDraft(
    widget.receiptStore,
    widget.initial?.receipt,
  );
  late DateTime _date = widget.initial?.date ?? DateTime.now();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _receipt.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseClp(_amount.text) ?? 0;
    if (amount == 0) {
      setState(() => _error = 'Ingresa un monto');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(
        Income(
          id: widget.initial?.id,
          amount: amount,
          date: _date,
          receipt: _receipt.value,
        ),
      );
      _receipt.markSaved();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (error) {
      debugPrint('could not save the income: $error');
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar el ingreso';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'Nuevo ingreso' : 'Editar ingreso'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              MoneyField(
                controller: _amount,
                autofocus: widget.initial == null,
                errorText: _error,
                onChanged: (_) {
                  if (_error != null) {
                    setState(() => _error = null);
                  }
                },
              ),
              const SizedBox(height: 16),
              DateField(
                label: 'Fecha',
                value: _date,
                onChanged: (value) => setState(() => _date = value),
              ),
              const SizedBox(height: 16),
              ReceiptField(draft: _receipt),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
