import 'package:flutter/material.dart';

import '../../../domain/models/reminder.dart';
import '../../core/format/dates.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/notice.dart';
import '../../core/widgets/section_title.dart';
import 'reminder_form_page.dart';
import 'reminder_setup_page.dart';
import 'reminders_view_model.dart';

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key, required this.viewModel});

  final RemindersViewModel viewModel;

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  void _open([Reminder? reminder]) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            ReminderFormPage(initial: reminder, onSave: widget.viewModel.save),
      ),
    );
  }

  void _openSetup() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReminderSetupPage(viewModel: widget.viewModel),
      ),
    );
  }

  Future<void> _delete(Reminder reminder) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Eliminar recordatorio',
      message: reminder.text,
    );
    if (!confirmed) {
      return;
    }
    try {
      await widget.viewModel.delete(reminder);
    } catch (error) {
      debugPrint('could not delete the reminder: $error');
      if (mounted) {
        showMessage(context, 'No se pudo eliminar.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final upcoming = viewModel.upcoming;
        final past = viewModel.past;
        return Scrollbar(
          child: ListView(
            padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pagePadding,
                  8,
                  AppTheme.pagePadding,
                  8,
                ),
                child: FilledButton.icon(
                  onPressed: _open,
                  icon: const Icon(Icons.add),
                  label: const Text('Nuevo recordatorio'),
                ),
              ),
              if (!viewModel.notificationsEnabled)
                Notice(
                  text: 'Las notificaciones estan bloqueadas.',
                  isError: true,
                  actionLabel: 'Permitir',
                  onAction: viewModel.openNotificationSettings,
                ),
              if (viewModel.background.late)
                Notice(
                  text:
                      'Un aviso no sono a su hora porque el telefono detuvo '
                      'D4G.',
                  isError: true,
                  actionLabel: 'Arreglar',
                  onAction: _openSetup,
                )
              else if (viewModel.needsSetup)
                Notice(
                  text: 'Falta un paso para que suenen con D4G cerrada.',
                  actionLabel: 'Configurar',
                  onAction: _openSetup,
                ),
              if (viewModel.failed)
                Notice(
                  text: 'No se pudieron cargar los recordatorios.',
                  isError: true,
                  actionLabel: 'Reintentar',
                  onAction: viewModel.load,
                ),
              if (viewModel.hasLoaded && upcoming.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Text(
                    'No tienes recordatorios pendientes',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              if (upcoming.isNotEmpty) const SectionTitle('Proximos'),
              for (final reminder in upcoming) ..._tile(reminder),
              if (past.isNotEmpty) const SectionTitle('Pasados'),
              for (final reminder in past) ..._tile(reminder),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _tile(Reminder reminder) => [
    _ReminderTile(
      reminder: reminder,
      onEdit: () => _open(reminder),
      onDelete: () => _delete(reminder),
    ),
    const Divider(),
  ];
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({
    required this.reminder,
    required this.onEdit,
    required this.onDelete,
  });

  final Reminder reminder;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String get _when {
    final at = reminder.nextAt;
    final now = DateTime.now();
    final text = '${at.dayNear(now)}, ${at.hourAndMinute}';
    if (reminder.state == ReminderState.done) {
      return '$text. Listo';
    }
    return reminder.repeat == ReminderRepeat.none
        ? text
        : '$text. ${reminder.repeat.label}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListTile(
      onTap: onEdit,
      contentPadding: const EdgeInsets.only(
        left: AppTheme.pagePadding,
        right: 8,
      ),
      title: Text(
        reminder.text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(
          color: reminder.isUpcoming ? null : muted,
        ),
      ),
      subtitle: Text(
        _when,
        style: theme.textTheme.bodyMedium?.copyWith(color: muted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Editar',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Eliminar',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
