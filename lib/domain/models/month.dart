class Month implements Comparable<Month> {
  const Month(this.year, this.month);

  Month.of(DateTime date) : this(date.year, date.month);

  factory Month.parse(String key) {
    final parts = key.split('-');
    return Month(int.parse(parts[0]), int.parse(parts[1]));
  }

  final int year;
  final int month;

  DateTime get firstDay => DateTime(year, month);

  Month get next => Month.of(DateTime(year, month + 1));
  Month get previous => Month.of(DateTime(year, month - 1));

  /// Sortable form such as 2026-12, also the prefix of stored dates.
  String get key => '$year-${month.toString().padLeft(2, '0')}';

  bool operator <(Month other) => compareTo(other) < 0;

  @override
  int compareTo(Month other) => key.compareTo(other.key);

  @override
  bool operator ==(Object other) =>
      other is Month && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => key;
}

/// Calendar days are stored as yyyy-MM-dd so a time zone change cannot move them.
String dayKey(DateTime date) =>
    '${Month.of(date).key}-${date.day.toString().padLeft(2, '0')}';

DateTime dayOf(DateTime date) => DateTime(date.year, date.month, date.day);
