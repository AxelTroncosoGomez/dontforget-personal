import 'package:flutter/material.dart' show TimeOfDay;
import 'package:intl/intl.dart';

import '../../../domain/models/month.dart';

const _locale = 'es';

String _capitalize(String text) => text[0].toUpperCase() + text.substring(1);

extension MonthFormat on Month {
  /// Diciembre 2026
  String get label =>
      _capitalize(DateFormat('MMMM yyyy', _locale).format(firstDay));

  /// dic 26
  String get axisLabel =>
      DateFormat('MMM yy', _locale).format(firstDay).replaceAll('.', '');

  /// diciembre
  String get shortLabel => DateFormat('MMMM', _locale).format(firstDay);
}

extension DateFormatting on DateTime {
  /// 31 de diciembre de 2026
  String get longDate => DateFormat.yMMMMd(_locale).format(this);

  /// 1 de enero
  String get dayAndMonth => DateFormat.MMMMd(_locale).format(this);

  /// Hoy, Ayer, Mañana or Jueves 31 de diciembre
  String relativeDay(DateTime today) {
    final days = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(year, month, day)).inDays;
    return switch (days) {
      0 => 'Hoy',
      1 => 'Ayer',
      -1 => 'Mañana',
      _ => _capitalize(DateFormat("EEEE d 'de' MMMM", _locale).format(this)),
    };
  }

  /// Like [relativeDay], with the year when the date could be misread.
  String dayNear(DateTime today) =>
      year == today.year || difference(today).inDays.abs() < 7
      ? relativeDay(today)
      : longDate;

  /// 14:44
  String get hourAndMinute => DateFormat('HH:mm').format(this);
}

/// 1:05:09, or 5:09 under an hour.
String formatClock(Duration value, {bool roundUp = false}) {
  final seconds = roundUp
      ? (value.inMilliseconds / 1000).ceil()
      : value.inSeconds;
  String two(int part) => part.toString().padLeft(2, '0');
  final hours = seconds ~/ 3600;
  final minutes = seconds ~/ 60 % 60;
  final rest = two(seconds % 60);
  return hours > 0 ? '$hours:${two(minutes)}:$rest' : '$minutes:$rest';
}

/// 09:05
String formatTimeOfDay(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';
