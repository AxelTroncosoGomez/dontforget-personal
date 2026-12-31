import 'package:flutter/material.dart';

import '../../../domain/models/block_rule.dart';

class RuleDialog extends StatefulWidget {
  const RuleDialog({super.key, this.initial});

  final BlockRule? initial;

  @override
  State<RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<RuleDialog> {
  late RuleType _type;
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.initial?.type ?? RuleType.prefix;
    _controller = TextEditingController(text: widget.initial?.pattern ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _hint {
    switch (_type) {
      case RuleType.exact:
        return '+56 9 1234 5678';
      case RuleType.prefix:
        return '+56 600 723';
      case RuleType.wildcard:
        return '600723*';
    }
  }

  String get _helper {
    switch (_type) {
      case RuleType.exact:
        return 'Coincide con el numero completo.';
      case RuleType.prefix:
        return 'Coincide si el numero empieza con estos digitos.';
      case RuleType.wildcard:
        return 'Usa * para cualquier secuencia y ? para un solo digito.';
    }
  }

  void _save() {
    final pattern = _controller.text.trim();
    String? error;
    if (pattern.isEmpty) {
      error = 'Ingresa un numero o patron';
    } else if (!RegExp(r'\d').hasMatch(pattern)) {
      error = 'Ingresa al menos un numero';
    } else if (RegExp(r'[A-Za-z]').hasMatch(pattern)) {
      error = 'Usa solo numeros y simbolos';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, BlockRule(type: _type, pattern: pattern));
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initial != null;
    return AlertDialog(
      title: Text(isEditing ? 'Editar regla' : 'Agregar regla'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<RuleType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Tipo de regla'),
              items: RuleType.values
                  .map(
                    (type) =>
                        DropdownMenuItem(value: type, child: Text(type.label)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _type = value;
                    _error = null;
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              autocorrect: false,
              // The phone keyboard has no question mark.
              keyboardType: _type == RuleType.wildcard
                  ? TextInputType.text
                  : TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Numero o patron',
                hintText: _hint,
                helperText: _helper,
                helperMaxLines: 3,
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
