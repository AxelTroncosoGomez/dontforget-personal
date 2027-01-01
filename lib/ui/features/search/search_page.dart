import 'package:flutter/material.dart';

import '../../../data/repositories/search_repository.dart';
import '../../../domain/models/search_entry.dart';
import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/notice.dart';
import '../../core/widgets/section_title.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.repository, required this.onOpen});

  final SearchRepository repository;

  /// Completes when the user comes back to the results.
  final Future<void> Function(SearchEntry entry) onOpen;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _query = TextEditingController();
  List<SearchEntry> _entries = const [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    var entries = _entries;
    var failed = false;
    try {
      entries = await widget.repository.getAll();
    } catch (error) {
      debugPrint('could not load the search data: $error');
      failed = true;
    }
    if (mounted) {
      setState(() {
        _entries = entries;
        _failed = failed;
      });
    }
  }

  Future<void> _open(SearchEntry entry) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await widget.onOpen(entry);
    if (mounted) {
      await _load();
    }
  }

  String _detail(SearchEntry entry) {
    final now = DateTime.now();
    return switch (entry) {
      NoteEntry(:final note) => note.updatedAt.dayNear(now),
      TodoEntry(:final item) => [item.status.label, ?item.project].join(', '),
      ReminderEntry(:final reminder) =>
        '${reminder.nextAt.dayNear(now)}, ${reminder.nextAt.hourAndMinute}',
      PurchaseEntry() => '${entry.place}, ${entry.date.dayNear(now)}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final query = _query.text.trim();
    final found = query.isEmpty
        ? const <SearchEntry>[]
        : _entries.where((entry) => entry.matches(query)).toList();
    final rows = <Widget>[];
    String? group;
    for (final entry in found) {
      if (entry.group != group) {
        group = entry.group;
        rows.add(SectionTitle(entry.group));
      }
      rows
        ..add(
          ListTile(
            onTap: () => _open(entry),
            title: Text(
              entry.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              _detail(entry),
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            trailing: entry is PurchaseEntry
                ? Text(
                    formatSignedClp(-entry.cost),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.error,
                      fontFeatures: tabularFigures,
                    ),
                  )
                : null,
          ),
        )
        ..add(const Divider());
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Buscar')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              8,
              AppTheme.pagePadding,
              8,
            ),
            child: TextField(
              controller: _query,
              autofocus: true,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Notas, tareas, recordatorios y gastos',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (_failed)
            Notice(
              text: 'No se pudo buscar.',
              isError: true,
              actionLabel: 'Reintentar',
              onAction: _load,
            ),
          Expanded(
            child: Scrollbar(
              child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
                itemCount: query.isNotEmpty && rows.isEmpty ? 1 : rows.length,
                itemBuilder: (_, index) => rows.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(40),
                        child: Text(
                          'No hay resultados',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                      )
                    : rows[index],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
