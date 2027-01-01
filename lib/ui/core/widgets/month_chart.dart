import 'dart:math';

import 'package:flutter/material.dart';

import '../../../domain/models/bill_stats.dart';
import '../format/dates.dart';
import '../format/money.dart';

/// Line of monthly amounts from zero. Months without records leave a gap.
class MonthChart extends StatelessWidget {
  const MonthChart({
    super.key,
    required this.points,
    required this.selected,
    required this.onSelected,
  });

  final List<MonthPoint> points;
  final int selected;
  final ValueChanged<int> onSelected;

  static const _height = 220.0;

  void _select(Offset position, _Layout layout) {
    var best = selected;
    var distance = double.infinity;
    for (final (index, point) in points.indexed) {
      final away = (layout.x(index) - position.dx).abs();
      if (point.amount != null && away < distance) {
        best = index;
        distance = away;
      }
    }
    if (best != selected) {
      onSelected(best);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label:
          'Grafico de ${points.length} meses. '
          '${points[selected].month.label}: '
          '${formatClp(points[selected].amount ?? 0)}',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = _Layout(
            points: points,
            size: Size(constraints.maxWidth, _height),
            style: style,
            scaler: scaler,
          );
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _select(details.localPosition, layout),
            onHorizontalDragUpdate: (details) =>
                _select(details.localPosition, layout),
            child: CustomPaint(
              size: layout.size,
              painter: _ChartPainter(
                layout: layout,
                selected: selected,
                scheme: theme.colorScheme,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Layout {
  _Layout({
    required this.points,
    required this.size,
    required this.style,
    required this.scaler,
  }) {
    final top = points.fold(0, (top, point) => max(top, point.amount ?? 0));
    step = _niceStep(top);
    ceiling = max(step, (top / step).ceil() * step);
    final widest = text(formatClp(ceiling));
    left = widest.width + 12;
    labelHeight = widest.height;
    bottom = size.height - labelHeight - 10;
  }

  final List<MonthPoint> points;
  final Size size;
  final TextStyle style;
  final TextScaler scaler;
  late final int step;
  late final int ceiling;
  late final double left;
  late final double labelHeight;
  late final double bottom;

  double get _top => labelHeight / 2 + 4;
  double get _right => size.width - 20;

  static int _niceStep(int top) {
    if (top <= 4) {
      return 1;
    }
    final raw = top / 4;
    final power = pow(10.0, (log(raw) / ln10).floor()).toDouble();
    final factor = [1, 2, 5, 10].firstWhere((f) => f * power >= raw);
    return (factor * power).round();
  }

  double x(int index) => points.length == 1
      ? (left + _right) / 2
      : left + 8 + (_right - left - 8) * index / (points.length - 1);

  double y(int amount) => bottom - (bottom - _top) * amount / ceiling;

  TextPainter text(String value) => TextPainter(
    text: TextSpan(text: value, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.layout,
    required this.selected,
    required this.scheme,
  });

  final _Layout layout;
  final int selected;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final points = layout.points;
    final grid = Paint()
      ..color = scheme.outlineVariant
      ..strokeWidth = 1;
    for (var value = 0; value <= layout.ceiling; value += layout.step) {
      final y = layout.y(value);
      canvas.drawLine(Offset(layout.left, y), Offset(size.width, y), grid);
      final label = layout.text(formatClp(value));
      label.paint(
        canvas,
        Offset(layout.left - 12 - label.width, y - label.height / 2),
      );
    }

    final selectedX = layout.x(selected);
    canvas.drawLine(
      Offset(selectedX, layout.y(layout.ceiling)),
      Offset(selectedX, layout.bottom),
      Paint()
        ..color = scheme.outline
        ..strokeWidth = 1,
    );

    final path = Path();
    var drawing = false;
    for (final (index, point) in points.indexed) {
      final amount = point.amount;
      if (amount == null) {
        drawing = false;
        continue;
      }
      final x = layout.x(index);
      final y = layout.y(amount);
      drawing ? path.lineTo(x, y) : path.moveTo(x, y);
      drawing = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = scheme.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    for (final (index, point) in points.indexed) {
      final amount = point.amount;
      if (amount == null) {
        continue;
      }
      final center = Offset(layout.x(index), layout.y(amount));
      final radius = index == selected ? 6.0 : 4.0;
      canvas
        ..drawCircle(center, radius + 2, Paint()..color = scheme.surface)
        ..drawCircle(center, radius, Paint()..color = scheme.primary);
    }
    _paintMonths(canvas, size);
  }

  // From the newest back, skipping the ones that would touch.
  void _paintMonths(Canvas canvas, Size size) {
    var limit = double.infinity;
    for (var index = layout.points.length - 1; index >= 0; index--) {
      final label = layout.text(layout.points[index].month.axisLabel);
      final x = min(
        max(0.0, layout.x(index) - label.width / 2),
        size.width - label.width,
      );
      if (x + label.width + 10 <= limit) {
        label.paint(canvas, Offset(x, layout.bottom + 8));
        limit = x;
      }
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}
