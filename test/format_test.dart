import 'package:dont4get/domain/models/month.dart';
import 'package:dont4get/ui/core/format/dates.dart';
import 'package:dont4get/ui/core/format/money.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  test('formatea pesos con espacios', () {
    expect(formatClp(45000), r'$45 000');
    expect(formatClp(1700689), r'$1 700 689');
    expect(formatClp(0), r'$0');
    expect(formatClp(-5200), r'-$5 200');
    expect(parseClp(r'$1 700 689'), 1700689);
    expect(parseClp(''), isNull);
  });

  test('agrupa al escribir y mantiene el cursor', () {
    final formatter = ClpInputFormatter();
    final typed = formatter.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(
        text: '45000',
        selection: TextSelection.collapsed(offset: 5),
      ),
    );
    expect(typed.text, '45 000');
    expect(typed.selection.end, 6);
    final middle = formatter.formatEditUpdate(
      typed,
      const TextEditingValue(
        text: '459 000',
        selection: TextSelection.collapsed(offset: 3),
      ),
    );
    expect(middle.text, '459 000');
    expect(middle.selection.end, 3);
  });

  test('formatea meses, dias y tiempos', () {
    expect(const Month(2026, 12).label, 'Diciembre 2026');
    expect(const Month(2026, 12).next, const Month(2027, 1));
    final today = DateTime(2026, 12, 31, 10);
    expect(DateTime(2026, 12, 31).relativeDay(today), 'Hoy');
    expect(DateTime(2026, 12, 30).relativeDay(today), 'Ayer');
    expect(DateTime(2026, 12, 29).relativeDay(today), 'Martes 29 de diciembre');
    expect(formatClock(const Duration(seconds: 65)), '1:05');
    expect(
      formatClock(const Duration(milliseconds: 59001), roundUp: true),
      '1:00',
    );
    expect(formatClock(const Duration(hours: 1, seconds: 9)), '1:00:09');
  });
}
