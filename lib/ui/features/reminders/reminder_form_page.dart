import 'package:flutter/material.dart';

import '../../../domain/models/month.dart';
import '../../../domain/models/reminder.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/form_action_bar.dart';
import '../../core/widgets/form_fields.dart';

class ReminderFormPage extends StatefulWidget {
  const ReminderFormPage({super.key, required this.onSave, this.initial});

  final Reminder? initial;
  final Future<void> Function(Reminder reminder) onSave;

  @override
  State<ReminderFormPage> createState() => _ReminderFormPageState();
}

class _ReminderFormPageState extends State<ReminderFormPage> {
  static const _defaultTime = TimeOfDay(hour: 9, minute: 0);

  late final _text = TextEditingController(text: widget.initial?.text ?? '');
  late DateTime _due = _initialDue();
  late ReminderRepeat _repeat = widget.initial?.repeat ?? ReminderRepeat.none;
  String? _textError;
  String? _dueError;
  bool _saving = false;

  DateTime _initialDue() {
    final initial = widget.initial;
    return initial != null && initial.due.isAfter(DateTime.now())
        ? initial.due
        : _afterMinutes(60);
  }

  /// Whole minutes, never earlier than asked.
  DateTime _afterMinutes(int minutes) {
    final target = DateTime.now().add(Duration(minutes: minutes, seconds: 59));
    return DateTime(
      target.year,
      target.month,
      target.day,
      target.hour,
      target.minute,
    );
  }

  DateTime _at(DateTime day, TimeOfDay time) =>
      DateTime(day.year, day.month, day.day, time.hour, time.minute);

  void _setDue(DateTime due) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _due = due;
      _dueError = null;
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _text.text.trim();
    final isPast = !_due.isAfter(DateTime.now());
    if (text.isEmpty || isPast) {
      setState(() {
        _textError = text.isEmpty ? 'Escribe que quieres recordar' : null;
        _dueError = isPast ? 'Elige una hora que no haya pasado' : null;
      });
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(
        Reminder(
          id: widget.initial?.id,
          text: text,
          due: _due,
          repeat: _repeat,
        ),
      );
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (error) {
      debugPrint('could not save the reminder: $error');
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'No se pudo guardar el recordatorio.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNew = widget.initial == null;
    final tomorrow = dayOf(DateTime.now()).add(const Duration(hours: 36));
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? 'Nuevo recordatorio' : 'Editar recordatorio'),
      ),
      body: Scrollbar(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppTheme.pagePadding),
          children: [
            TextField(
              controller: _text,
              autofocus: isNew,
              minLines: 1,
              maxLines: 4,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Que quieres recordar',
                counterText: '',
                errorText: _textError,
              ),
              onChanged: (_) {
                if (_textError != null) {
                  setState(() => _textError = null);
                }
              },
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('En 30 min'),
                  onPressed: () => _setDue(_afterMinutes(30)),
                ),
                ActionChip(
                  label: const Text('En 1 hora'),
                  onPressed: () => _setDue(_afterMinutes(60)),
                ),
                ActionChip(
                  label: const Text('Mañana a las 9'),
                  onPressed: () => _setDue(_at(tomorrow, _defaultTime)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DateField(
              label: 'Fecha',
              value: _due,
              future: true,
              onChanged: (day) =>
                  _setDue(_at(day, TimeOfDay.fromDateTime(_due))),
            ),
            const SizedBox(height: 16),
            TimeField(
              label: 'Hora',
              value: TimeOfDay.fromDateTime(_due),
              onChanged: (time) => _setDue(_at(_due, time)),
            ),
            if (_dueError case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  error,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<ReminderRepeat>(
              initialValue: _repeat,
              decoration: const InputDecoration(labelText: 'Repetir'),
              items: [
                for (final repeat in ReminderRepeat.values)
                  DropdownMenuItem(value: repeat, child: Text(repeat.label)),
              ],
              onChanged: (value) => setState(() => _repeat = value!),
            ),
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
