import 'package:flutter/material.dart';

import '../../../data/repositories/bills_repository.dart';
import '../../../data/repositories/ledger_repository.dart';
import '../../../domain/models/bill.dart';
import '../../../domain/models/bill_stats.dart';
import '../../../domain/models/month.dart';
import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/filter_chips.dart';
import '../../core/widgets/month_chart.dart';
import '../../core/widgets/notice.dart';
import '../../core/widgets/section_title.dart';

class BillStatsPage extends StatefulWidget {
  const BillStatsPage({super.key, required this.bills, required this.ledger});

  final BillsRepository bills;
  final LedgerRepository ledger;

  @override
  State<BillStatsPage> createState() => _BillStatsPageState();
}

class _BillStatsPageState extends State<BillStatsPage> {
  static const _ranges = {'6 meses': 6, '12 meses': 12};

  BillStats? _stats;
  bool _failed = false;

  /// A group, the name of a bill, or null for all of them.
  String? _filter;
  String? _range = '12 meses';
  Month? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    BillStats? stats;
    try {
      stats = BillStats(
        records: await widget.bills.getRecords(),
        incomes: await widget.ledger.monthlyIncome(),
        current: Month.of(DateTime.now()),
      );
    } catch (error) {
      debugPrint('could not load the statistics: $error');
    }
    if (mounted) {
      setState(() {
        _stats = stats;
        _failed = stats == null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    return Scaffold(
      appBar: AppBar(title: const Text('Estadisticas')),
      body: _failed
          ? Align(
              alignment: Alignment.topCenter,
              child: Notice(
                text: 'No se pudieron cargar las estadisticas.',
                isError: true,
                actionLabel: 'Reintentar',
                onAction: _load,
              ),
            )
          : stats == null
          ? const Center(child: CircularProgressIndicator())
          : stats.records.isEmpty
          ? const _Empty()
          : _buildStats(stats),
    );
  }

  Widget _buildStats(BillStats stats) {
    final kind = BillKind.values
        .where((kind) => kind.plural == _filter)
        .firstOrNull;
    final series = stats.series(
      kind: kind,
      name: kind == null ? _filter : null,
      months: _ranges[_range],
    );
    final names = {for (final record in stats.records) record.name};
    return Scrollbar(
      child: ListView(
        padding: EdgeInsets.only(top: 8, bottom: BottomPadding.of(context)),
        children: [
          FilterChips(
            allLabel: 'Todos',
            options: [
              for (final kind in BillKind.values) kind.plural,
              ...names,
            ],
            selected: _filter,
            onSelected: (filter) => setState(() => _filter = filter),
          ),
          FilterChips(
            allLabel: 'Todo',
            options: _ranges.keys.toList(),
            selected: _range,
            onSelected: (range) => setState(() => _range = range),
          ),
          if (series.every((point) => point.amount == null))
            const Padding(
              padding: EdgeInsets.all(40),
              child: Text(
                'Sin pagos registrados en este periodo',
                textAlign: TextAlign.center,
              ),
            )
          else
            ..._history(stats, series),
          const SizedBox(height: 16),
          const Divider(),
          ..._impact(stats.impact),
          const SizedBox(height: 16),
          const Divider(),
          const SectionTitle('Cuanto ha cambiado cada pago'),
          for (final change in stats.changes) _ChangeTile(change: change),
        ],
      ),
    );
  }

  List<Widget> _history(BillStats stats, List<MonthPoint> series) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    var index = series.indexWhere(
      (point) => point.month == _selected && point.amount != null,
    );
    if (index < 0) {
      index = series.lastIndexWhere((point) => point.amount != null);
    }
    final point = series[index];
    final known = series.where((point) => point.amount != null).toList();
    // The month in progress is still missing payments.
    final closed = known
        .where((point) => point.month != stats.current)
        .toList();
    final sample = closed.isEmpty ? known : closed;
    final sorted = [...sample]..sort((a, b) => a.amount!.compareTo(b.amount!));
    final average =
        sample.fold(0, (sum, point) => sum + point.amount!) ~/ sample.length;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          20,
          AppTheme.pagePadding,
          12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              point.month == stats.current
                  ? '${point.month.label}, mes en curso'
                  : point.month.label,
              style: muted,
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatClp(point.amount!),
                style: theme.textTheme.displaySmall,
              ),
            ),
            const SizedBox(height: 16),
            MonthChart(
              points: series,
              selected: index,
              onSelected: (index) =>
                  setState(() => _selected = series[index].month),
            ),
          ],
        ),
      ),
      _ValueRow(label: 'Promedio', amount: average),
      _ValueRow(
        label: 'Minimo, ${sorted.first.month.axisLabel}',
        amount: sorted.first.amount!,
      ),
      _ValueRow(
        label: 'Maximo, ${sorted.last.month.axisLabel}',
        amount: sorted.last.amount!,
      ),
      ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(
          horizontal: AppTheme.pagePadding,
        ),
        title: const Text('Ver mes a mes'),
        children: [
          for (final point in series.reversed)
            _ValueRow(label: point.month.label, amount: point.amount),
        ],
      ),
    ];
  }

  List<Widget> _impact(BillImpact? impact) {
    final theme = Theme.of(context);
    if (impact == null) {
      return [
        const SectionTitle('Impacto en tus ingresos'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppTheme.pagePadding),
          child: Text(
            'Registra un ingreso en un mes con pagos para ver esta cifra.',
          ),
        ),
      ];
    }
    return [
      const SectionTitle('Impacto en tus ingresos'),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          0,
          AppTheme.pagePadding,
          8,
        ),
        child: Text(
          'En ${impact.month.label.toLowerCase()}, tus pagos fueron el '
          '${impact.percentOf(impact.total)}% de tus ingresos.',
          style: theme.textTheme.titleMedium,
        ),
      ),
      for (final MapEntry(key: kind, value: amount) in impact.byKind.entries)
        _ValueRow(
          label: '${kind.plural}, ${impact.percentOf(amount)}%',
          amount: amount,
        ),
      _ValueRow(label: 'Ingresos', amount: impact.income),
    ];
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Text(
            'Aun no hay pagos registrados',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Marca pagos como pagados y aqui veras como cambian mes a mes.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.amount});

  final String label;
  final int? amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.pagePadding,
        vertical: 6,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            amount == null ? 'Sin registro' : formatClp(amount!),
            style: amount == null
                ? theme.textTheme.bodyMedium?.copyWith(color: muted)
                : theme.textTheme.titleMedium?.copyWith(
                    fontFeatures: tabularFigures,
                  ),
          ),
        ],
      ),
    );
  }
}

class _ChangeTile extends StatelessWidget {
  const _ChangeTile({required this.change});

  final BillChange change;

  String _against(String label, int before) {
    final delta = change.amount - before;
    if (delta == 0) {
      return '$label: igual';
    }
    final percent = before == 0 ? '' : ' (${(delta * 100 / before).round()}%)';
    return '$label: ${formatSignedClp(delta)}$percent';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = [
      if (change.yearBefore case final before?) _against('En un año', before),
      if (change.monthBefore case final before?)
        _against('Desde el mes anterior', before),
    ];
    return ListTile(
      title: Text(change.name, style: theme.textTheme.titleMedium),
      subtitle: Text(
        lines.isEmpty
            ? 'Falta un mes anterior para comparar'
            : lines.join('\n'),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Text(
        formatClp(change.amount),
        style: theme.textTheme.titleMedium?.copyWith(
          fontFeatures: tabularFigures,
        ),
      ),
    );
  }
}
