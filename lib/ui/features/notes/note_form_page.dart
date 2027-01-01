import 'package:flutter/material.dart';

import '../../../domain/models/note.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/form_action_bar.dart';

class NoteFormPage extends StatefulWidget {
  const NoteFormPage({
    super.key,
    required this.note,
    required this.onSave,
    required this.onDelete,
  });

  final Note note;
  final Future<void> Function(String text) onSave;
  final Future<void> Function() onDelete;

  @override
  State<NoteFormPage> createState() => _NoteFormPageState();
}

class _NoteFormPageState extends State<NoteFormPage> {
  late final _text = TextEditingController(text: widget.note.text);
  bool _showError = false;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String failure) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (error) {
      debugPrint('could not change the note: $error');
      if (mounted) {
        setState(() => _busy = false);
        showMessage(context, failure);
      }
    }
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    _run(() => widget.onSave(text), 'No se pudo guardar la nota.');
  }

  Future<void> _delete() async {
    final confirmed = await confirmDelete(
      context,
      title: 'Eliminar nota',
      message: 'No se puede recuperar.',
    );
    if (confirmed && mounted) {
      await _run(widget.onDelete, 'No se pudo eliminar la nota.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nota'),
        actions: [
          IconButton(
            tooltip: 'Eliminar nota',
            onPressed: _busy ? null : _delete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppTheme.pagePadding),
        child: TextField(
          controller: _text,
          expands: true,
          maxLines: null,
          textAlignVertical: TextAlignVertical.top,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Escribe tu nota',
            errorText: _showError ? 'La nota esta vacia' : null,
          ),
          onChanged: (_) {
            if (_showError) {
              setState(() => _showError = false);
            }
          },
        ),
      ),
      bottomNavigationBar: FormActionBar(
        child: FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Guardar'),
        ),
      ),
    );
  }
}
