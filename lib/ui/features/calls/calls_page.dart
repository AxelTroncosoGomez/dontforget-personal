import 'package:flutter/material.dart';

import '../../../domain/models/block_rule.dart';
import '../../../domain/models/call_record.dart';
import '../../core/format/dates.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/section_title.dart';
import 'calls_view_model.dart';
import 'rule_dialog.dart';
import 'test_number_dialog.dart';

class CallsPage extends StatefulWidget {
  const CallsPage({super.key, required this.viewModel});

  final CallsViewModel viewModel;

  @override
  State<CallsPage> createState() => _CallsPageState();
}

class _CallsPageState extends State<CallsPage> {
  CallsViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  Future<void> _activate() async {
    try {
      await _viewModel.activate();
    } catch (error) {
      debugPrint('could not request the role: $error');
      if (mounted) {
        showMessage(context, 'No se pudo activar el bloqueo.');
      }
    }
  }

  Future<void> _editRule([int? index]) async {
    final rules = _viewModel.rules;
    final result = await showDialog<BlockRule>(
      context: context,
      builder: (_) => RuleDialog(initial: index == null ? null : rules[index]),
    );
    if (result == null) {
      return;
    }
    final updated = [...rules];
    if (index == null) {
      updated.add(result);
    } else {
      updated[index] = result;
    }
    await _save(updated);
  }

  Future<void> _save(List<BlockRule> rules) async {
    try {
      await _viewModel.saveRules(rules);
    } catch (error) {
      debugPrint('could not save the rules: $error');
      if (mounted) {
        showMessage(context, 'No se pudo guardar la regla.');
      }
    }
  }

  void _testNumber() {
    showDialog<void>(
      context: context,
      builder: (_) => TestNumberDialog(testNumber: _viewModel.testNumber),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        if (!_viewModel.hasLoaded) {
          return const Center(child: CircularProgressIndicator());
        }
        final rules = _viewModel.rules;
        final history = _viewModel.history;
        return Scrollbar(
          child: ListView(
            padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
            children: [
              _StatusHeader(
                active: _viewModel.active,
                onActivate: _activate,
                onTest: _testNumber,
              ),
              const Divider(),
              SectionTitle(
                'Reglas',
                trailing: TextButton.icon(
                  onPressed: _editRule,
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar'),
                ),
              ),
              if (rules.isEmpty)
                const ListTile(
                  title: Text('Sin reglas'),
                  subtitle: Text('Agrega una para empezar a bloquear.'),
                ),
              for (final (index, rule) in rules.indexed) ...[
                ListTile(
                  title: Text(rule.pattern),
                  subtitle: Text(rule.type.label),
                  onTap: () => _editRule(index),
                  contentPadding: const EdgeInsets.only(
                    left: AppTheme.pagePadding,
                    right: 8,
                  ),
                  trailing: IconButton(
                    tooltip: 'Eliminar',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _save([...rules]..removeAt(index)),
                  ),
                ),
                const Divider(),
              ],
              const SectionTitle('Llamadas revisadas'),
              if (history.isEmpty)
                const ListTile(
                  title: Text('Todavia no hay llamadas'),
                  subtitle: Text(
                    'Cada llamada entrante que se revise va a quedar aqui.',
                  ),
                ),
              for (final record in history) ...[
                _HistoryTile(record: record),
                const Divider(),
              ],
              const _Limits(),
            ],
          ),
        );
      },
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({
    required this.active,
    required this.onActivate,
    required this.onTest,
  });

  final bool active;
  final VoidCallback onActivate;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.pagePadding,
        12,
        AppTheme.pagePadding,
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                active ? Icons.shield : Icons.shield_outlined,
                color: active ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  active ? 'Bloqueo activado' : 'Bloqueo desactivado',
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            active
                ? 'Las llamadas que coincidan con tus reglas se rechazan sin sonar. El telefono puede anotarlas como bloqueadas en su historial.'
                : 'Activalo para rechazar las llamadas que coincidan con tus reglas.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (!active) ...[
                Expanded(
                  child: FilledButton(
                    onPressed: onActivate,
                    child: const Text('Activar bloqueo'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: OutlinedButton(
                  onPressed: onTest,
                  child: const Text('Probar numero'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.record});

  final CallRecord record;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final number = record.number;
    final result = record.failed
        ? 'No se pudo revisar'
        : record.blocked
        ? 'Bloqueada por ${record.matchedPattern ?? 'una regla'}'
        : 'Permitida, ninguna regla coincide';
    final time = record.timestamp;
    return ListTile(
      leading: Icon(
        record.blocked ? Icons.block : Icons.call_received,
        color: record.blocked ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: Text(number == null || number.isEmpty ? 'Sin numero' : number),
      subtitle: Text(
        '$result\n${time.relativeDay(DateTime.now())}, ${time.hourAndMinute}',
      ),
    );
  }
}

class _Limits extends StatelessWidget {
  const _Limits();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppTheme.pagePadding),
      child: Text(
        'Las llamadas de tus contactos y las de numero oculto siempre suenan. Para probar el bloqueo, usa un numero que no tengas guardado.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
