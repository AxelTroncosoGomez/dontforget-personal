import 'package:flutter/material.dart';

import '../../../domain/models/ledger.dart';
import '../../core/format/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/form_action_bar.dart';
import '../../core/widgets/form_fields.dart';
import 'ledger_view_model.dart';

class ExpenseFormPage extends StatefulWidget {
  const ExpenseFormPage({super.key, required this.viewModel, this.initial});

  final LedgerViewModel viewModel;
  final Expense? initial;

  @override
  State<ExpenseFormPage> createState() => _ExpenseFormPageState();
}

class _ItemRow {
  _ItemRow([ExpenseItem? item])
    : name = TextEditingController(text: item?.name ?? ''),
      cost = TextEditingController(
        text: item == null ? '' : groupThousands('${item.cost}'),
      );

  final TextEditingController name;
  final TextEditingController cost;

  int get amount => parseClp(cost.text) ?? 0;
  bool get isBlank => name.text.trim().isEmpty && cost.text.isEmpty;
  bool get isComplete => name.text.trim().isNotEmpty && amount > 0;

  void dispose() {
    name.dispose();
    cost.dispose();
  }
}

class _ExpenseFormPageState extends State<ExpenseFormPage> {
  // Dropdown value that opens the dialog instead of selecting a place.
  static const _addPlace = '';

  late ExpenseCategory _category =
      widget.initial?.category ?? ExpenseCategory.supermarket;
  late String? _place = widget.initial?.place;
  late DateTime _date = widget.initial?.date ?? DateTime.now();
  late final List<_ItemRow> _rows = [
    if (widget.initial case final initial?)
      for (final item in initial.items) _ItemRow(item)
    else
      _ItemRow(),
  ];
  List<String> _places = const [];
  int _placeFieldVersion = 0;
  String? _placeError;
  bool _showItemErrors = false;
  bool _saving = false;

  int get _total => _rows.fold(0, (sum, row) => sum + row.amount);

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPlaces() async {
    final category = _category;
    if (!category.hasPlaces) {
      return;
    }
    try {
      final places = await widget.viewModel.getPlaces(category);
      if (mounted && category == _category) {
        setState(() => _places = places);
      }
    } catch (error) {
      debugPrint('could not load the places: $error');
    }
  }

  void _selectCategory(ExpenseCategory? category) {
    if (category == null || category == _category) {
      return;
    }
    setState(() {
      _category = category;
      _place = null;
      _places = const [];
      _placeError = null;
    });
    _loadPlaces();
  }

  Future<void> _selectPlace(String? value) async {
    if (value != _addPlace) {
      setState(() {
        _place = value;
        _placeError = null;
      });
      return;
    }
    final category = _category;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _PlaceDialog(label: category.placeLabel!),
    );
    if (!mounted) {
      return;
    }
    if (name != null) {
      try {
        _place = await widget.viewModel.addPlace(category, name);
        _placeError = null;
        await _loadPlaces();
      } catch (error) {
        debugPrint('could not add the place: $error');
        if (mounted) {
          showMessage(context, 'No se pudo agregar.');
        }
      }
    }
    if (mounted) {
      // Rebuilds the field so it stops showing "Agregar otro".
      setState(() => _placeFieldVersion++);
    }
  }

  void _removeRow(_ItemRow row) {
    setState(() => _rows.remove(row));
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  Future<void> _save() async {
    final filled = _rows.where((row) => !row.isBlank).toList();
    final missingPlace = _category.hasPlaces && _place == null;
    if (missingPlace ||
        filled.isEmpty ||
        filled.any((row) => !row.isComplete)) {
      setState(() {
        _placeError = missingPlace ? 'Elige una opcion' : null;
        _showItemErrors = true;
      });
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.viewModel.saveExpense(
        Expense(
          id: widget.initial?.id,
          category: _category,
          place: _category.hasPlaces ? _place : null,
          date: _date,
          items: [
            for (final row in filled)
              ExpenseItem(name: row.name.text.trim(), cost: row.amount),
          ],
        ),
      );
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (error) {
      debugPrint('could not save the expense: $error');
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'No se pudo guardar el gasto.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.initial != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Editar gasto' : 'Nuevo gasto')),
      body: Scrollbar(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppTheme.pagePadding),
          children: [
            DropdownButtonFormField<ExpenseCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Categoria'),
              items: [
                for (final category in ExpenseCategory.values)
                  DropdownMenuItem(
                    value: category,
                    child: Text(category.label),
                  ),
              ],
              onChanged: _selectCategory,
            ),
            if (_category.placeLabel case final placeLabel?) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey((_category, _places.length, _placeFieldVersion)),
                initialValue: _places.contains(_place) ? _place : null,
                decoration: InputDecoration(
                  labelText: placeLabel,
                  errorText: _placeError,
                ),
                items: [
                  for (final place in _places)
                    DropdownMenuItem(value: place, child: Text(place)),
                  DropdownMenuItem(
                    value: _addPlace,
                    child: Text(
                      'Agregar otro',
                      style: TextStyle(color: theme.colorScheme.primary),
                    ),
                  ),
                ],
                onChanged: _selectPlace,
              ),
            ],
            const SizedBox(height: 24),
            Text('Items', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            for (final row in _rows)
              Padding(
                key: ObjectKey(row),
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildRow(row),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _rows.add(_ItemRow())),
                icon: const Icon(Icons.add),
                label: const Text('Agregar item'),
              ),
            ),
            const SizedBox(height: 16),
            DateField(
              label: 'Fecha',
              value: _date,
              onChanged: (value) => setState(() => _date = value),
            ),
          ],
        ),
      ),
      bottomNavigationBar: FormActionBar(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total', style: theme.textTheme.bodySmall),
                  Text(formatClp(_total), style: theme.textTheme.titleLarge),
                ],
              ),
            ),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(isEditing ? 'Guardar' : 'Ingresar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(_ItemRow row) {
    final validate =
        _showItemErrors && (!row.isBlank || _rows.every((r) => r.isBlank));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: row.name,
            keyboardType: TextInputType.text,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Nombre',
              errorText: validate && row.name.text.trim().isEmpty
                  ? 'Falta'
                  : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: MoneyField(
            controller: row.cost,
            label: 'Costo',
            errorText: validate && row.amount == 0 ? 'Falta' : null,
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (_rows.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: IconButton(
              tooltip: 'Quitar item',
              onPressed: () => _removeRow(row),
              icon: const Icon(Icons.close),
            ),
          ),
      ],
    );
  }
}

class _PlaceDialog extends StatefulWidget {
  const _PlaceDialog({required this.label});

  final String label;

  @override
  State<_PlaceDialog> createState() => _PlaceDialogState();
}

class _PlaceDialogState extends State<_PlaceDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final name = _controller.text.trim();
    if (name.isNotEmpty) {
      Navigator.pop(context, name);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Agregar otro'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        autocorrect: false,
        maxLength: 50,
        keyboardType: TextInputType.text,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(labelText: widget.label, counterText: ''),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Agregar')),
      ],
    );
  }
}
