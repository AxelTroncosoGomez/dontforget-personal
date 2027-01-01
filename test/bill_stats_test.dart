import 'package:dont4get/domain/models/bill.dart';
import 'package:dont4get/domain/models/bill_stats.dart';
import 'package:dont4get/domain/models/month.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const december = Month(2026, 12);
  const january = Month(2027, 1);

  BillRecord record(
    String name,
    Month month,
    int amount, [
    BillKind kind = BillKind.account,
  ]) => BillRecord(name: name, kind: kind, month: month, amount: amount);

  final stats = BillStats(
    records: [
      record('Luz', const Month(2025, 12), 20000),
      record('Luz', const Month(2026, 10), 28000),
      record('Luz', december, 30000),
      record('Arriendo', const Month(2026, 11), 400000),
      record('Arriendo', december, 420000),
      record('Musica', december, 5000, BillKind.subscription),
      record('Musica', const Month(2027, 3), 9999, BillKind.subscription),
    ],
    incomes: {december: 1000000, january: 1000000},
    current: january,
  );

  test('un mes sin registro queda como hueco y no como cero', () {
    final light = stats.series(name: 'Luz', months: 6);
    expect(light.map((point) => point.amount), [
      null,
      null,
      28000,
      null,
      30000,
    ]);
    expect(light.last.month, december);
    expect(stats.series(name: 'Luz'), hasLength(13));
    expect(stats.series(name: 'Nada'), isEmpty);
  });

  test('los totales separan cuentas y suscripciones', () {
    expect(stats.totals()[december], 455000);
    expect(stats.totals(kind: BillKind.subscription), {december: 5000});
  });

  test('el impacto usa el ultimo mes con ingresos y pagos', () {
    final impact = stats.impact!;
    expect(impact.month, december);
    expect(impact.percentOf(impact.total), 46);
    expect(impact.byKind[BillKind.account], 450000);
  });

  test('los cambios parten por lo que mas subio', () {
    final changes = stats.changes;
    expect(changes.map((change) => change.name), ['Luz', 'Arriendo', 'Musica']);
    expect(changes.first.yearBefore, 20000);
    expect(changes.first.monthBefore, isNull);
    expect(changes[1].monthBefore, 400000);
    expect(changes.last.growth, isNull);
  });
}
