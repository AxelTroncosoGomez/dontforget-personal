import 'note.dart';
import 'reminder.dart';
import 'todo_item.dart';

/// Something the general search can find.
sealed class SearchEntry {
  const SearchEntry();

  String get group;
  String get title;

  /// Everything that can be matched.
  String get text => title;

  /// True when every word of [query] appears, ignoring case and accents.
  bool matches(String query) {
    final content = _fold(text);
    return _fold(
      query,
    ).split(RegExp(r'\s+')).every((word) => content.contains(word));
  }

  static String _fold(String text) {
    const from = 'áéíóúüñ';
    const to = 'aeiouun';
    var folded = text.toLowerCase();
    for (var i = 0; i < from.length; i++) {
      folded = folded.replaceAll(from[i], to[i]);
    }
    return folded;
  }
}

class NoteEntry extends SearchEntry {
  const NoteEntry(this.note);

  final Note note;

  @override
  String get group => 'Notas';
  @override
  String get title => note.text;
}

class TodoEntry extends SearchEntry {
  const TodoEntry(this.item);

  final TodoItem item;

  @override
  String get group => 'Tareas';
  @override
  String get title => item.title;
  @override
  String get text => '${item.title} ${item.project ?? ''}';
}

class ReminderEntry extends SearchEntry {
  const ReminderEntry(this.reminder);

  final Reminder reminder;

  @override
  String get group => 'Recordatorios';
  @override
  String get title => reminder.text;
}

class PurchaseEntry extends SearchEntry {
  const PurchaseEntry({
    required this.name,
    required this.cost,
    required this.place,
    required this.date,
  });

  final String name;
  final int cost;
  final String place;
  final DateTime date;

  @override
  String get group => 'Gastos';
  @override
  String get title => name;
  @override
  String get text => '$name $place';
}
