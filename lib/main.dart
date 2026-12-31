import 'package:flutter/material.dart';

import 'block_rule.dart';
import 'call_blocking.dart';
import 'call_diagnostics.dart';
import 'data/repositories/todo_repository.dart';
import 'data/services/app_database.dart';
import 'ui/features/todo/todo_page.dart';
import 'ui/features/todo/todo_view_model.dart';

void main() {
  runApp(const D4GApp());
}

class D4GApp extends StatelessWidget {
  const D4GApp({super.key, this.callBlocking, this.todoRepository});

  final CallBlocking? callBlocking;
  final TodoRepository? todoRepository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'D4G',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: HomeShell(
        callBlocking: callBlocking ?? CallBlocking(),
        todoRepository: todoRepository,
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.callBlocking,
    this.todoRepository,
  });

  final CallBlocking callBlocking;
  final TodoRepository? todoRepository;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  static const _titles = ['Inicio', 'Bloqueo de llamadas', 'TODO', 'Ajustes'];

  final _scaffoldKey = GlobalKey<ScaffoldState>();

  late final TodoViewModel _todoViewModel;

  int _selectedIndex = 0;
  bool _active = false;
  bool _statusLoading = true;
  bool _rulesLoading = true;
  bool _lastCallLoading = true;
  List<BlockRule> _rules = const [];
  LastCallInfo? _lastCall;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _todoViewModel = TodoViewModel(
      widget.todoRepository ?? TodoRepository(AppDatabase()),
    );
    _refreshAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _todoViewModel.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
      _refreshLastCall();
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([_refreshStatus(), _loadRules(), _refreshLastCall()]);
  }

  Future<void> _refreshLastCall() async {
    LastCallInfo? lastCall;
    try {
      lastCall = await widget.callBlocking.getLastCall();
    } catch (_) {
      lastCall = null;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _lastCall = lastCall;
      _lastCallLoading = false;
    });
  }

  Future<void> _refreshStatus() async {
    bool active;
    try {
      active = await widget.callBlocking.isRoleHeld();
    } catch (_) {
      active = false;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _active = active;
      _statusLoading = false;
    });
  }

  Future<void> _loadRules() async {
    List<BlockRule> rules;
    try {
      rules = await widget.callBlocking.getRules();
    } catch (_) {
      rules = const [];
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _rules = rules;
      _rulesLoading = false;
    });
  }

  Future<void> _activate() async {
    try {
      await widget.callBlocking.requestRole();
      await _refreshStatus();
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el dialogo del sistema')),
      );
    }
  }

  Future<void> _saveRules(List<BlockRule> rules) async {
    final previous = _rules;
    setState(() => _rules = rules);
    try {
      await widget.callBlocking.saveRules(rules);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _rules = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar la regla')),
      );
    }
  }

  Future<void> _openRuleDialog({int? index}) async {
    final existing = index == null ? null : _rules[index];
    final result = await showDialog<BlockRule>(
      context: context,
      builder: (_) => RuleDialog(initial: existing),
    );
    if (result == null) {
      return;
    }
    final updated = [..._rules];
    if (index == null) {
      updated.add(result);
    } else {
      updated[index] = result;
    }
    await _saveRules(updated);
  }

  Future<void> _deleteRule(int index) async {
    final updated = [..._rules]..removeAt(index);
    await _saveRules(updated);
  }

  Future<void> _openTestNumberDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => TestNumberDialog(
        testNumber: widget.callBlocking.testNumber,
      ),
    );
  }

  void _selectPage(int index) {
    setState(() => _selectedIndex = index);
    _scaffoldKey.currentState?.closeDrawer();
    if (index == 1) {
      _refreshLastCall();
    }
    if (index == 2 && !_todoViewModel.hasLoaded) {
      _todoViewModel.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(title: Text(_titles[_selectedIndex])),
      drawer: NavigationDrawer(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectPage,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 20, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('D4G', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'dont4get.fyi',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const NavigationDrawerDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: Text('Inicio'),
          ),
          const NavigationDrawerDestination(
            icon: Icon(Icons.phone_disabled_outlined),
            selectedIcon: Icon(Icons.phone_disabled),
            label: Text('Llamadas'),
          ),
          const NavigationDrawerDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: Text('TODO'),
          ),
          const Divider(indent: 28, endIndent: 28),
          const NavigationDrawerDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: Text('Ajustes'),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 1:
        return _CallBlockingPage(
          active: _active,
          statusLoading: _statusLoading,
          rules: _rules,
          rulesLoading: _rulesLoading,
          lastCall: _lastCall,
          lastCallLoading: _lastCallLoading,
          onActivate: _activate,
          onAddRule: () => _openRuleDialog(),
          onEditRule: (index) => _openRuleDialog(index: index),
          onDeleteRule: _deleteRule,
          onTestNumber: _openTestNumberDialog,
        );
      case 2:
        return TodoPage(viewModel: _todoViewModel);
      case 3:
        return const _SettingsPage();
      default:
        return _HomePage(
          active: _active,
          rulesCount: _rules.length,
          onOpenBlocking: () => setState(() => _selectedIndex = 1),
        );
    }
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage({
    required this.active,
    required this.rulesCount,
    required this.onOpenBlocking,
  });

  final bool active;
  final int rulesCount;
  final VoidCallback onOpenBlocking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rulesLabel = rulesCount == 1
        ? '1 regla configurada'
        : '$rulesCount reglas configuradas';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      child: Icon(
                        active ? Icons.shield : Icons.shield_outlined,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bloqueo de llamadas',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            active ? 'Activado' : 'Desactivado',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: active
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(rulesLabel, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  onPressed: onOpenBlocking,
                  icon: const Icon(Icons.tune),
                  label: const Text('Administrar bloqueo'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Card(
          child: ListTile(
            leading: Icon(Icons.public),
            title: Text('dont4get.fyi'),
            subtitle: Text('Espacio personal para tus reglas y servicios.'),
          ),
        ),
      ],
    );
  }
}

class _CallBlockingPage extends StatelessWidget {
  const _CallBlockingPage({
    required this.active,
    required this.statusLoading,
    required this.rules,
    required this.rulesLoading,
    required this.lastCall,
    required this.lastCallLoading,
    required this.onActivate,
    required this.onAddRule,
    required this.onEditRule,
    required this.onDeleteRule,
    required this.onTestNumber,
  });

  final bool active;
  final bool statusLoading;
  final List<BlockRule> rules;
  final bool rulesLoading;
  final LastCallInfo? lastCall;
  final bool lastCallLoading;
  final VoidCallback onActivate;
  final VoidCallback onAddRule;
  final ValueChanged<int> onEditRule;
  final ValueChanged<int> onDeleteRule;
  final VoidCallback onTestNumber;

  String _displayNumber(LastCallInfo info) {
    final raw = info.rawHandle;
    if (raw == null) {
      return 'Sin numero';
    }
    return raw.replaceFirst(RegExp(r'^tel:', caseSensitive: false), '');
  }

  String _resultText(LastCallInfo info) {
    if (info.error != null) {
      return 'No se pudo analizar la llamada.';
    }
    if (info.blocked) {
      return 'Bloqueada por la regla ${info.matchedPattern ?? ''}'.trim();
    }
    return 'No coincidio con ninguna regla.';
  }

  String _formatTimestamp(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final call = lastCall;
    final statusText = statusLoading
        ? 'Consultando estado...'
        : (active ? 'Bloqueo activado' : 'Bloqueo desactivado');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      active ? Icons.shield : Icons.shield_outlined,
                      size: 48,
                      color: active
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(statusText, style: theme.textTheme.titleLarge),
                          const SizedBox(height: 4),
                          Text(
                            active
                                ? 'Las llamadas que coincidan con tus reglas se rechazan sin sonar ni quedar en el historial.'
                                : 'Activa el bloqueo para rechazar las llamadas que coincidan con tus reglas.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!statusLoading && !active) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onActivate,
                      icon: const Icon(Icons.shield_outlined),
                      label: const Text('Activar bloqueo'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onTestNumber,
            icon: const Icon(Icons.science_outlined),
            label: const Text('Probar numero'),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Ultima llamada recibida',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (lastCallLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (call == null)
                  Text(
                    'Todavia no se ha registrado ninguna llamada.',
                    style: theme.textTheme.bodyMedium,
                  )
                else ...[
                  Text(
                    'Numero recibido: ${_displayNumber(call)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (call.normalized.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Digitos: ${call.normalized}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    _resultText(call),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: call.blocked
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_formatTimestamp(call.timestamp)} | Llamadas evaluadas: ${call.callCount}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text('Reglas de bloqueo', style: theme.textTheme.titleMedium),
            ),
            TextButton.icon(
              onPressed: onAddRule,
              icon: const Icon(Icons.add),
              label: const Text('Agregar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (rulesLoading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (rules.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Sin reglas'),
              subtitle: Text(
                'Las llamadas no se bloquearan hasta que agregues una regla.',
              ),
            ),
          )
        else
          for (var i = 0; i < rules.length; i++)
            Card(
              child: ListTile(
                leading: CircleAvatar(child: Icon(_iconFor(rules[i].type))),
                title: Text(rules[i].pattern),
                subtitle: Text(rules[i].type.label),
                onTap: () => onEditRule(i),
                trailing: IconButton(
                  tooltip: 'Eliminar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => onDeleteRule(i),
                ),
              ),
            ),
        if (!rulesLoading && rules.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Toca una regla para editarla.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ],
    );
  }

  IconData _iconFor(RuleType type) {
    switch (type) {
      case RuleType.exact:
        return Icons.pin_outlined;
      case RuleType.prefix:
        return Icons.list_alt_outlined;
      case RuleType.wildcard:
        return Icons.auto_awesome_outlined;
    }
  }
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Version'),
                subtitle: Text('1.2.0'),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.public),
                title: Text('Sitio'),
                subtitle: Text('dont4get.fyi'),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Privacidad'),
                subtitle: Text(
                  'Las reglas se guardan solo en este telefono.',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class RuleDialog extends StatefulWidget {
  const RuleDialog({super.key, this.initial});

  final BlockRule? initial;

  @override
  State<RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<RuleDialog> {
  late RuleType _type;
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.initial?.type ?? RuleType.prefix;
    _controller = TextEditingController(text: widget.initial?.pattern ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _hint {
    switch (_type) {
      case RuleType.exact:
        return '+56 9 1234 5678';
      case RuleType.prefix:
        return '+56 600 723';
      case RuleType.wildcard:
        return '600723*';
    }
  }

  String get _helper {
    switch (_type) {
      case RuleType.exact:
        return 'Coincide con el numero completo.';
      case RuleType.prefix:
        return 'Coincide si el numero empieza con estos digitos.';
      case RuleType.wildcard:
        return 'Usa * para cualquier secuencia y ? para un solo digito.';
    }
  }

  void _save() {
    final pattern = _controller.text.trim();
    String? error;
    if (pattern.isEmpty) {
      error = 'Ingresa un numero o patron';
    } else if (!RegExp(r'\d').hasMatch(pattern)) {
      error = 'Ingresa al menos un numero';
    } else if (RegExp(r'[A-Za-z]').hasMatch(pattern)) {
      error = 'Usa solo numeros y simbolos';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, BlockRule(type: _type, pattern: pattern));
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initial != null;
    return AlertDialog(
      title: Text(isEditing ? 'Editar regla' : 'Agregar regla'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<RuleType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Tipo de regla'),
              items: RuleType.values
                  .map(
                    (type) => DropdownMenuItem(
                      value: type,
                      child: Text(type.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _type = value;
                    _error = null;
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Numero o patron',
                hintText: _hint,
                helperText: _helper,
                helperMaxLines: 3,
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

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
            ? 'Se bloquearia con la regla ${result.matchedPattern ?? ''}'.trim()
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
