import 'package:flutter/material.dart';

import '../../../domain/models/todo_item.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/form_action_bar.dart';

class TodoFormPage extends StatefulWidget {
  const TodoFormPage({
    super.key,
    required this.item,
    required this.projects,
    required this.onSave,
  });

  final TodoItem item;

  /// Projects already in use, offered as shortcuts.
  final List<String> projects;
  final Future<void> Function(TodoItem item) onSave;

  @override
  State<TodoFormPage> createState() => _TodoFormPageState();
}

class _TodoFormPageState extends State<TodoFormPage> {
  late final _title = TextEditingController(text: widget.item.title);
  late final _project = TextEditingController(text: widget.item.project ?? '');
  late TodoStatus _status = widget.item.status;
  late TodoPriority _priority = widget.item.priority;
  bool _showError = false;

  @override
  void dispose() {
    _title.dispose();
    _project.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _showError = true);
      return;
    }
    await widget.onSave(
      TodoItem(
        id: widget.item.id,
        title: _title.text,
        status: _status,
        priority: _priority,
        project: _project.text,
        createdAt: widget.item.createdAt,
        updatedAt: widget.item.updatedAt,
      ),
    );
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editar tarea')),
      body: Scrollbar(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppTheme.pagePadding),
          children: [
            TextField(
              controller: _title,
              minLines: 1,
              maxLines: 4,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Tarea',
                errorText: _showError ? 'Escribe la tarea' : null,
              ),
              onChanged: (_) {
                if (_showError) {
                  setState(() => _showError = false);
                }
              },
            ),
            _label('Estado'),
            Wrap(
              spacing: 8,
              children: [
                for (final status in TodoStatus.values)
                  ChoiceChip(
                    label: Text(status.label),
                    selected: status == _status,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _status = status),
                  ),
              ],
            ),
            _label('Prioridad'),
            Wrap(
              spacing: 8,
              children: [
                for (final priority in TodoPriority.values)
                  ChoiceChip(
                    label: Text(priority.label),
                    selected: priority == _priority,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _priority = priority),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _project,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Proyecto (opcional)',
                counterText: '',
              ),
            ),
            if (widget.projects.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final project in widget.projects)
                    ActionChip(
                      label: Text(project),
                      onPressed: () => _project.text = project,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: FormActionBar(
        child: FilledButton(onPressed: _save, child: const Text('Guardar')),
      ),
    );
  }
}
