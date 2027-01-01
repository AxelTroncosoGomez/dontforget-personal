import 'package:flutter/material.dart';

import '../../../domain/models/todo_item.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/filter_chips.dart';
import '../../core/widgets/section_title.dart';
import 'todo_form_page.dart';
import 'todo_view_model.dart';

class TodoPage extends StatefulWidget {
  const TodoPage({super.key, required this.viewModel});

  final TodoViewModel viewModel;

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _controller.text.trim();
    if (title.isEmpty) {
      return;
    }
    await widget.viewModel.add(title);
    if (!mounted) {
      return;
    }
    _controller.clear();
  }

  void _editTodo(TodoItem item) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TodoFormPage(
          item: item,
          projects: widget.viewModel.projects,
          onSave: widget.viewModel.update,
        ),
      ),
    );
  }

  Future<void> _deleteTodo(TodoItem item) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Eliminar tarea',
      message: item.title,
    );
    if (confirmed) {
      await widget.viewModel.delete(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final viewModel = widget.viewModel;
        final todos = viewModel.visible;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                8,
                AppTheme.pagePadding,
                12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        hintText: 'Agregar una tarea',
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _submit,
                    tooltip: 'Agregar tarea',
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(56),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ),
            if (viewModel.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Material(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: theme.colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            viewModel.errorMessage!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Cerrar aviso',
                          onPressed: viewModel.clearError,
                          icon: Icon(
                            Icons.close,
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (viewModel.projects.isNotEmpty) ...[
              FilterChips(
                allLabel: 'Todos',
                options: viewModel.projects,
                selected: viewModel.selectedProject,
                onSelected: viewModel.selectProject,
              ),
              const SizedBox(height: 4),
            ],
            if (viewModel.isLoading && todos.isEmpty)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (todos.isEmpty)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'No tienes tareas todavia.',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Agrega tu primera tarea arriba.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
                    children: [
                      for (final status in TodoStatus.values)
                        ..._group(
                          status,
                          todos.where((item) => item.status == status),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _group(TodoStatus status, Iterable<TodoItem> items) => [
    if (items.isNotEmpty) SectionTitle(status.label),
    for (final item in items) ...[
      _TodoTile(
        item: item,
        onToggle: () => widget.viewModel.toggle(item),
        onEdit: () => _editTodo(item),
        onDelete: () => _deleteTodo(item),
      ),
      const Divider(),
    ],
  ];
}

class _TodoTile extends StatelessWidget {
  const _TodoTile({
    required this.item,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final TodoItem item;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final isUrgent = item.priority == TodoPriority.high && !item.completed;
    final details = [
      if (item.priority != TodoPriority.normal)
        'Prioridad ${item.priority.label.toLowerCase()}',
      ?item.project,
    ];
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Checkbox(value: item.completed, onChanged: (_) => onToggle()),
      title: Text(
        item.title,
        style: item.completed
            ? TextStyle(
                decoration: TextDecoration.lineThrough,
                color: theme.colorScheme.outline,
              )
            : null,
      ),
      subtitle: details.isEmpty
          ? null
          : Text(
              details.join(', '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isUrgent ? StatusColors.of(context).pending : muted,
              ),
            ),
      onTap: onEdit,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Editar tarea',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Eliminar tarea',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
