import 'package:flutter/foundation.dart';

import '../../../data/repositories/todo_repository.dart';
import '../../../domain/models/todo_item.dart';

class TodoViewModel extends ChangeNotifier {
  TodoViewModel(this._repository);

  final TodoRepository _repository;

  List<TodoItem> _todos = const [];
  List<TodoItem> get todos => _todos;

  String? _project;
  String? get selectedProject => _project;

  List<String> get projects =>
      {for (final item in _todos) ?item.project}.toList()..sort();

  /// Tasks of the selected project, or all of them.
  List<TodoItem> get visible => _project == null
      ? _todos
      : _todos.where((item) => item.project == _project).toList();

  void selectProject(String? project) {
    _project = project;
    notifyListeners();
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasLoaded = false;
  bool get hasLoaded => _hasLoaded;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    if (_isLoading) {
      return;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _reload();
      _hasLoaded = true;
    } catch (_) {
      _errorMessage = 'No se pudieron cargar las tareas.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> add(String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      return;
    }
    try {
      await _repository.add(trimmed, project: _project);
      await _reload();
    } catch (_) {
      _errorMessage = 'No se pudo agregar la tarea.';
    }
    notifyListeners();
  }

  Future<void> toggle(TodoItem item) async {
    try {
      await _repository.update(
        item.withStatus(item.completed ? TodoStatus.pending : TodoStatus.done),
      );
      await _reload();
    } catch (_) {
      _errorMessage = 'No se pudo actualizar la tarea.';
    }
    notifyListeners();
  }

  Future<void> update(TodoItem item) async {
    try {
      await _repository.update(item);
      await _reload();
    } catch (_) {
      _errorMessage = 'No se pudo actualizar la tarea.';
    }
    notifyListeners();
  }

  Future<void> delete(int id) async {
    try {
      await _repository.delete(id);
      await _reload();
    } catch (_) {
      _errorMessage = 'No se pudo eliminar la tarea.';
    }
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _reload() async {
    _todos = await _repository.getAll();
    if (!projects.contains(_project)) {
      _project = null;
    }
    _errorMessage = null;
  }
}
