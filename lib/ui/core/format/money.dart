import 'dart:math';

import 'package:flutter/services.dart';

/// Chilean pesos with spaces between thousands: $45 000.
String formatClp(int amount) {
  final sign = amount < 0 ? '-' : '';
  return '$sign\$${groupThousands(amount.abs().toString())}';
}

/// With an explicit sign: +$45 000 or -$5 200.
String formatSignedClp(int amount) =>
    amount > 0 ? '+${formatClp(amount)}' : formatClp(amount);

String groupThousands(String digits) {
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(' ');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

int? parseClp(String text) => int.tryParse(text.replaceAll(RegExp(r'\D'), ''));

/// Groups thousands while typing and keeps the cursor after the same digit.
class ClpInputFormatter extends TextInputFormatter {
  static const maxDigits = 12;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (raw.length > maxDigits) {
      return oldValue;
    }
    final digits = raw.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final text = groupThousands(digits);
    final cursor = max(0, newValue.selection.end);
    final digitsAfter = newValue.text
        .substring(min(cursor, newValue.text.length))
        .replaceAll(RegExp(r'\D'), '')
        .length;
    var offset = text.length;
    for (var pending = digitsAfter; pending > 0 && offset > 0; offset--) {
      if (text[offset - 1] != ' ') {
        pending--;
      }
    }
    // Stay before the space, or backspace would only delete the separator.
    if (offset > 0 && text[offset - 1] == ' ') {
      offset--;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
