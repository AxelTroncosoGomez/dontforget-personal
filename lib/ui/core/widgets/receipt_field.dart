import 'package:flutter/material.dart';

import '../../../data/services/receipt_store.dart';
import '../../../domain/models/receipt.dart';
import 'dialogs.dart';

/// Tracks the receipt of a form so that only the saved file is kept.
class ReceiptDraft extends ValueNotifier<Receipt?> {
  ReceiptDraft(this._store, Receipt? original)
    : _original = original,
      super(original);

  final ReceiptStore _store;
  final Receipt? _original;
  bool _saved = false;
  bool _disposed = false;

  Future<void> pick() async {
    final picked = await _store.pick();
    if (picked == null) {
      return;
    }
    if (_disposed) {
      await _store.delete(picked);
      return;
    }
    replace(picked);
  }

  void replace(Receipt? receipt) {
    final previous = value;
    if (previous != null && previous != _original) {
      _delete(previous);
    }
    value = receipt;
  }

  Future<bool> open() => _store.open(value!);

  /// Call after the form is stored; the replaced file is no longer needed.
  void markSaved() {
    _saved = true;
    final original = _original;
    if (original != null && original != value) {
      _delete(original);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final current = value;
    if (!_saved && current != null && current != _original) {
      _delete(current);
    }
    super.dispose();
  }

  void _delete(Receipt receipt) {
    _store.delete(receipt).onError((error, _) {
      debugPrint('could not delete a receipt: $error');
    });
  }
}

class ReceiptField extends StatelessWidget {
  const ReceiptField({super.key, required this.draft});

  final ReceiptDraft draft;

  Future<void> _pick(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await draft.pick();
    } catch (error) {
      debugPrint('could not attach a receipt: $error');
      if (context.mounted) {
        showMessage(context, 'No se pudo adjuntar. Usa un PDF, JPG o PNG.');
      }
    }
  }

  Future<void> _open(BuildContext context) async {
    var opened = false;
    try {
      opened = await draft.open();
    } catch (error) {
      debugPrint('could not open a receipt: $error');
    }
    if (!opened && context.mounted) {
      showMessage(context, 'No se pudo abrir el comprobante.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ValueListenableBuilder(
      valueListenable: draft,
      builder: (context, receipt, _) {
        return Material(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => receipt == null ? _pick(context) : _open(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
              child: Row(
                children: [
                  Icon(
                    receipt == null
                        ? Icons.upload_file_outlined
                        : Icons.description_outlined,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          receipt?.name ?? 'Adjuntar comprobante',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge,
                        ),
                        Text(
                          receipt == null
                              ? 'Opcional. PDF, JPG o PNG'
                              : 'Toca para verlo',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (receipt == null)
                    const SizedBox(height: 48)
                  else
                    IconButton(
                      tooltip: 'Quitar comprobante',
                      onPressed: () => draft.replace(null),
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
