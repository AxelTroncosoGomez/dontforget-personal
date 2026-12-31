import 'package:flutter/material.dart';

import '../../../domain/models/call_record.dart';

class TestNumberDialog extends StatefulWidget {
  const TestNumberDialog({super.key, required this.testNumber});

  final Future<TestNumberResult> Function(String number) testNumber;

  @override
  State<TestNumberDialog> createState() => _TestNumberDialogState();
}

class _TestNumberDialogState extends State<TestNumberDialog> {
  final _controller = TextEditingController();
  bool _testing = false;
  String? _error;
  TestNumberResult? _result;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final number = _controller.text.trim();
    if (!RegExp(r'\d').hasMatch(number)) {
      setState(() {
        _error = 'Ingresa un numero';
        _result = null;
      });
      return;
    }
    setState(() {
      _testing = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await widget.testNumber(number);
      if (!mounted) {
        return;
      }
      setState(() {
        _result = result;
        _testing = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'No se pudo probar el numero';
        _testing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _result;
    final resultText = result == null
        ? ''
        : (result.blocked
              ? 'Se bloquearia con la regla ${result.matchedPattern ?? ''}'
                    .trim()
              : 'No coincide con ninguna regla.');

    return AlertDialog(
      title: const Text('Probar numero'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Escribe un numero para ver si alguna regla lo bloquearia.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Numero',
                hintText: '+56 9 1234 5678',
                errorText: _error,
              ),
              onSubmitted: (_) => _run(),
            ),
            if (_testing) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
            if (result != null) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      resultText,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (result.blocked && result.matchedType != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        result.matchedType!.label,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _testing ? null : () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
        FilledButton(
          onPressed: _testing ? null : _run,
          child: const Text('Probar'),
        ),
      ],
    );
  }
}
