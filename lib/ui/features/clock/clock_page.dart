import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../domain/models/clock_snapshot.dart';
import '../../core/format/dates.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/notice.dart';
import 'clock_view_model.dart';

enum _Mode { timer, stopwatch }

class ClockPage extends StatefulWidget {
  const ClockPage({super.key, required this.viewModel});

  final ClockViewModel viewModel;

  @override
  State<ClockPage> createState() => _ClockPageState();
}

class _ClockPageState extends State<ClockPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => setState(() {}));
  _Mode? _chosenMode;

  /// Opens on whatever is already running.
  _Mode get _mode {
    final snapshot = widget.viewModel.snapshot;
    return _chosenMode ??
        (snapshot.timerStatus == ClockStatus.idle &&
                snapshot.stopwatchStatus != ClockStatus.idle
            ? _Mode.stopwatch
            : _Mode.timer);
  }

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onChanged);
    widget.viewModel.refresh();
    _syncTicker();
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    _ticker.dispose();
    super.dispose();
  }

  void _onChanged() {
    setState(() {});
    _syncTicker();
  }

  void _syncTicker() {
    final running = widget.viewModel.snapshot.isRunning;
    if (running && !_ticker.isActive) {
      _ticker.start();
    } else if (!running && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListView(
      padding: EdgeInsets.only(bottom: BottomPadding.of(context, minimum: 24)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.pagePadding,
            8,
            AppTheme.pagePadding,
            8,
          ),
          child: SegmentedButton<_Mode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Mode.timer, label: Text('Timer')),
              ButtonSegment(value: _Mode.stopwatch, label: Text('Cronometro')),
            ],
            selected: {_mode},
            onSelectionChanged: (value) =>
                setState(() => _chosenMode = value.single),
          ),
        ),
        if (viewModel.failed)
          Notice(
            text: 'No se pudo actualizar el tiempo.',
            isError: true,
            actionLabel: 'Reintentar',
            onAction: viewModel.refresh,
          ),
        if (!viewModel.snapshot.canShowBubble)
          Notice(
            text: 'Permite la burbuja para ver el tiempo al minimizar.',
            actionLabel: 'Permitir',
            onAction: viewModel.requestBubble,
          ),
        const SizedBox(height: 32),
        if (_mode == _Mode.timer)
          _TimerView(viewModel: viewModel)
        else
          _StopwatchView(viewModel: viewModel),
      ],
    );
  }
}

class _BigTime extends StatelessWidget {
  const _BigTime(this.text, {this.suffix = '', this.color});

  final String text;
  final String suffix;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.displayMedium?.copyWith(
      fontSize: 84,
      height: 1,
      letterSpacing: -2,
      color: color,
      fontFeatures: tabularFigures,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.pagePadding),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            text: text,
            children: [
              TextSpan(
                text: suffix,
                style: const TextStyle(fontSize: 40, letterSpacing: 0),
              ),
            ],
          ),
          style: style,
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.primary, this.secondary});

  final Widget primary;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.pagePadding),
      child: Row(
        children: [
          if (secondary != null) ...[
            Expanded(child: secondary!),
            const SizedBox(width: 12),
          ],
          Expanded(child: primary),
        ],
      ),
    );
  }
}

class _TimerView extends StatelessWidget {
  const _TimerView({required this.viewModel});

  final ClockViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final snapshot = viewModel.snapshot;
    final scheme = Theme.of(context).colorScheme;
    if (snapshot.timerStatus == ClockStatus.idle) {
      return _TimerSetup(
        key: ValueKey(snapshot.timerTotal),
        initial: snapshot.timerTotal == Duration.zero
            ? const Duration(minutes: 5)
            : snapshot.timerTotal,
        onStart: viewModel.startTimer,
      );
    }
    if (snapshot.timerStatus == ClockStatus.ringing) {
      return Column(
        children: [
          _BigTime('0:00', color: scheme.error),
          const SizedBox(height: 12),
          Text(
            'Termino el timer',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 40),
          _Actions(
            primary: FilledButton(
              onPressed: viewModel.resetTimer,
              child: const Text('Detener'),
            ),
          ),
        ],
      );
    }
    final remaining = viewModel.timerRemaining;
    final running = snapshot.timerStatus == ClockStatus.running;
    return Column(
      children: [
        _BigTime(formatClock(remaining, roundUp: true)),
        const SizedBox(height: 28),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.pagePadding),
          child: LinearProgressIndicator(
            value:
                remaining.inMilliseconds /
                snapshot.timerTotal.inMilliseconds.clamp(1, 1 << 40),
            backgroundColor: scheme.surfaceContainerHighest,
            minHeight: 4,
          ),
        ),
        const SizedBox(height: 40),
        _Actions(
          secondary: OutlinedButton(
            onPressed: viewModel.resetTimer,
            child: const Text('Cancelar'),
          ),
          primary: FilledButton(
            onPressed: running ? viewModel.pauseTimer : viewModel.resumeTimer,
            child: Text(running ? 'Pausar' : 'Seguir'),
          ),
        ),
      ],
    );
  }
}

class _TimerSetup extends StatefulWidget {
  const _TimerSetup({super.key, required this.initial, required this.onStart});

  final Duration initial;
  final ValueChanged<Duration> onStart;

  @override
  State<_TimerSetup> createState() => _TimerSetupState();
}

class _TimerSetupState extends State<_TimerSetup> {
  static const _presets = [1, 3, 5, 10, 15, 30];

  late final _hours = FixedExtentScrollController(
    initialItem: widget.initial.inHours,
  );
  late final _minutes = FixedExtentScrollController(
    initialItem: widget.initial.inMinutes % 60,
  );
  late final _seconds = FixedExtentScrollController(
    initialItem: widget.initial.inSeconds % 60,
  );
  late Duration _value = widget.initial;

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _read() {
    // Looping wheels report positions beyond one turn.
    setState(() {
      _value = Duration(
        hours: _hours.selectedItem % 24,
        minutes: _minutes.selectedItem % 60,
        seconds: _seconds.selectedItem % 60,
      );
    });
  }

  void _select(int minutes) {
    _hours.jumpToItem(0);
    _minutes.jumpToItem(minutes);
    _seconds.jumpToItem(0);
    _read();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.pagePadding),
          child: Row(
            children: [
              _Wheel(
                label: 'horas',
                count: 24,
                controller: _hours,
                onChanged: _read,
              ),
              _Wheel(
                label: 'min',
                count: 60,
                controller: _minutes,
                onChanged: _read,
              ),
              _Wheel(
                label: 'seg',
                count: 60,
                controller: _seconds,
                onChanged: _read,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          children: [
            for (final minutes in _presets)
              ActionChip(
                label: Text('$minutes min'),
                onPressed: () => _select(minutes),
              ),
          ],
        ),
        const SizedBox(height: 32),
        _Actions(
          primary: FilledButton(
            onPressed: _value == Duration.zero
                ? null
                : () => widget.onStart(_value),
            child: const Text('Iniciar'),
          ),
        ),
      ],
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    required this.label,
    required this.count,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final int count;
  final FixedExtentScrollController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(
            height: 176,
            child: CupertinoPicker(
              scrollController: controller,
              itemExtent: 56,
              looping: true,
              onSelectedItemChanged: (_) => onChanged(),
              children: [
                for (var i = 0; i < count; i++)
                  Center(
                    child: Text(
                      i.toString().padLeft(2, '0'),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StopwatchView extends StatelessWidget {
  const _StopwatchView({required this.viewModel});

  final ClockViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final status = viewModel.snapshot.stopwatchStatus;
    final elapsed = viewModel.stopwatchElapsed;
    final tenths = elapsed.inMilliseconds ~/ 100 % 10;
    return Column(
      children: [
        _BigTime(formatClock(elapsed), suffix: '.$tenths'),
        const SizedBox(height: 48),
        _Actions(
          secondary: status == ClockStatus.idle
              ? null
              : OutlinedButton(
                  onPressed: viewModel.resetStopwatch,
                  child: const Text('Reiniciar'),
                ),
          primary: status == ClockStatus.running
              ? FilledButton(
                  onPressed: viewModel.pauseStopwatch,
                  child: const Text('Pausar'),
                )
              : FilledButton(
                  onPressed: viewModel.startStopwatch,
                  child: Text(
                    status == ClockStatus.idle ? 'Iniciar' : 'Seguir',
                  ),
                ),
        ),
      ],
    );
  }
}
