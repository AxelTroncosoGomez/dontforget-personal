import 'package:flutter/material.dart';

import '../../../domain/models/note.dart';
import '../../core/format/dates.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/filter_chips.dart';
import '../../core/widgets/notice.dart';
import 'note_form_page.dart';
import 'notes_view_model.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key, required this.viewModel});

  final NotesViewModel viewModel;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      return;
    }
    try {
      await widget.viewModel.add(text);
      _text.clear();
    } catch (error) {
      debugPrint('could not add the note: $error');
      if (mounted) {
        showMessage(context, 'No se pudo guardar la nota.');
      }
    }
  }

  void _open(Note note) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => NoteFormPage(
          note: note,
          onSave: (text) => widget.viewModel.update(note, text),
          onDelete: () => widget.viewModel.delete(note),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final notes = viewModel.notes;
        final tags = viewModel.tags;
        return Scrollbar(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pagePadding,
                  8,
                  AppTheme.pagePadding,
                  12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    TextField(
                      controller: _text,
                      minLines: 2,
                      maxLines: 6,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText:
                            'Escribe una idea. Usa #etiqueta para ordenar',
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _add,
                      child: const Text('Guardar nota'),
                    ),
                  ],
                ),
              ),
              if (viewModel.failed)
                Notice(
                  text: 'No se pudieron cargar las notas.',
                  isError: true,
                  actionLabel: 'Reintentar',
                  onAction: viewModel.load,
                ),
              if (tags.isNotEmpty) ...[
                FilterChips(
                  allLabel: 'Todas',
                  prefix: '#',
                  options: tags,
                  selected: viewModel.selectedTag,
                  onSelected: viewModel.selectTag,
                ),
                const SizedBox(height: 8),
              ],
              if (viewModel.hasLoaded && notes.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Text(
                    'Aun no tienes notas',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              for (final note in notes) ...[
                _NoteTile(note: note, onTap: () => _open(note)),
                const Divider(),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note, required this.onTap});

  final Note note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final at = note.updatedAt;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppTheme.pagePadding,
        vertical: 4,
      ),
      title: Text(
        note.text,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyLarge,
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          '${at.dayNear(DateTime.now())}, ${at.hourAndMinute}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
