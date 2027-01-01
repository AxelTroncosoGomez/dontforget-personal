import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/services/bank_app.dart';
import '../../../domain/models/bill.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/form_action_bar.dart';

/// Creates or edits a bill. Pops with the saved setup.
class BillSetupPage extends StatefulWidget {
  const BillSetupPage({super.key, this.initial, required this.onSave});

  final BillSetup? initial;

  /// Returns false when the name is taken.
  final Future<bool> Function(BillSetup setup) onSave;

  @override
  State<BillSetupPage> createState() => _BillSetupPageState();
}

class _BillSetupPageState extends State<BillSetupPage> {
  late final _initial = widget.initial ?? const BillSetup(name: '');
  late final _name = TextEditingController(text: _initial.name);
  late final _url = TextEditingController(
    text: _initial.payUrl?.toString() ?? '',
  );
  late final _client = TextEditingController(text: _initial.clientNumber ?? '');
  late final _day = TextEditingController(text: '${_initial.chargeDay}');
  late BillKind _kind = _initial.kind;
  late PayMethod _method = _initial.method ?? PayMethod.credit;
  late bool _usesBank = _initial.usesBank;
  String? _nameError;
  String? _urlError;
  String? _dayError;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _client.dispose();
    _day.dispose();
    super.dispose();
  }

  /// Null when the text is not a secure web address.
  static Uri? _parseUrl(String text) {
    final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
    return uri != null && uri.scheme == 'https' && uri.host.contains('.')
        ? uri
        : null;
  }

  Future<void> _save() async {
    final isSubscription = _kind == BillKind.subscription;
    final name = _name.text.trim();
    final urlText = _url.text.trim();
    final url = urlText.isEmpty ? null : _parseUrl(urlText);
    final day = int.tryParse(_day.text) ?? 0;
    setState(() {
      _nameError = name.isEmpty ? 'Escribe un nombre' : null;
      _urlError = !isSubscription && urlText.isNotEmpty && url == null
          ? 'Debe ser una direccion https'
          : null;
      _dayError = isSubscription && (day < 1 || day > 31)
          ? 'Escribe un dia entre 1 y 31'
          : null;
    });
    if ((_nameError ?? _urlError ?? _dayError) != null) {
      return;
    }
    final client = _client.text.trim();
    final setup = BillSetup(
      name: name,
      kind: _kind,
      payUrl: url,
      clientNumber: client.isEmpty ? null : client,
      usesBank: _usesBank,
      method: isSubscription ? _method : _initial.method,
      chargeDay: isSubscription ? day : _initial.chargeDay,
    );
    setState(() => _saving = true);
    try {
      final saved = await widget.onSave(setup);
      if (!mounted) {
        return;
      }
      if (saved) {
        Navigator.pop(context, setup);
        return;
      }
      setState(() => _nameError = 'Ya tienes un pago con ese nombre');
    } catch (error) {
      debugPrint('could not save the bill setup: $error');
      if (mounted) {
        showMessage(context, 'No se pudo guardar.');
      }
    }
    if (mounted) {
      setState(() => _saving = false);
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _chips<T>(
    List<T> values,
    T selected,
    String Function(T) label,
    ValueChanged<T> onSelected,
  ) => Wrap(
    spacing: 8,
    children: [
      for (final value in values)
        ChoiceChip(
          label: Text(label(value)),
          selected: value == selected,
          showCheckmark: false,
          onSelected: (_) => setState(() => onSelected(value)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initial == null ? 'Agregar pago' : 'Editar pago'),
      ),
      body: Scrollbar(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppTheme.pagePadding),
          children: [
            TextField(
              controller: _name,
              autofocus: widget.initial == null,
              autocorrect: false,
              maxLength: 50,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Nombre',
                counterText: '',
                errorText: _nameError,
              ),
            ),
            _label('Tipo'),
            _chips(
              BillKind.values,
              _kind,
              (kind) => kind.label,
              (kind) => _kind = kind,
            ),
            const SizedBox(height: 8),
            Text(
              _kind == BillKind.subscription
                  ? 'Se cobra sola. Tu solo confirmas el monto.'
                  : 'La pagas tu cada mes.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (_kind == BillKind.subscription) ...[
              _label('Medio de pago'),
              _chips(
                PayMethod.values,
                _method,
                (method) => method.label,
                (method) => _method = method,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _day,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                decoration: InputDecoration(
                  labelText: 'Dia de cobro',
                  errorText: _dayError,
                ),
              ),
            ] else ...[
              const SizedBox(height: 24),
              TextField(
                controller: _url,
                autocorrect: false,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Enlace de pago (opcional)',
                  errorText: _urlError,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _client,
                autocorrect: false,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Numero de cliente (opcional)',
                  helperText: 'Se guarda solo en este telefono',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Se paga por transferencia'),
                subtitle: const Text(
                  'Muestra un boton para abrir ${BankApp.name}',
                ),
                value: _usesBank,
                onChanged: (value) => setState(() => _usesBank = value),
              ),
            ],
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
