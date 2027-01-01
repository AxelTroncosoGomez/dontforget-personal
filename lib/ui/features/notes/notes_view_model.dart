import 'package:flutter/foundation.dart';

import '../../../data/repositories/notes_repository.dart';
import '../../../domain/models/note.dart';

class NotesViewModel extends ChangeNotifier {
  NotesViewModel(this._repository);

  final NotesRepository _repository;

  List<Note> _notes = const [];
  String? _tag;
  bool hasLoaded = false;
  bool failed = false;

  /// Every tag in use, in alphabetical order.
  List<String> get tags =>
      {for (final note in _notes) ...note.tags}.toList()..sort();

  String? get selectedTag => _tag;

  List<Note> get notes {
    final tag = _tag;
    return tag == null
        ? _notes
        : _notes.where((note) => note.tags.contains(tag)).toList();
  }

  Future<void> load() async {
    try {
      _notes = await _repository.getAll();
      if (!tags.contains(_tag)) {
        _tag = null;
      }
      hasLoaded = true;
      failed = false;
    } catch (error) {
      debugPrint('could not load the notes: $error');
      failed = true;
    }
    notifyListeners();
  }

  void selectTag(String? tag) {
    _tag = tag;
    notifyListeners();
  }

  Future<void> add(String text) async {
    await _repository.add(text);
    _tag = null;
    await load();
  }

  Future<void> update(Note note, String text) async {
    await _repository.update(note.id!, text);
    await load();
  }

  Future<void> delete(Note note) async {
    await _repository.delete(note.id!);
    await load();
  }
}
