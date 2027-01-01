enum TodoStatus {
  doing('En curso'),
  pending('Por hacer'),
  done('Hecho');

  const TodoStatus(this.label);

  final String label;
}

enum TodoPriority {
  high('Alta'),
  normal('Normal'),
  low('Baja');

  const TodoPriority(this.label);

  final String label;
}

class TodoItem {
  const TodoItem({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.status = TodoStatus.pending,
    this.priority = TodoPriority.normal,
    this.project,
  });

  final int id;
  final String title;
  final TodoStatus status;
  final TodoPriority priority;
  final String? project;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get completed => status == TodoStatus.done;

  TodoItem withStatus(TodoStatus status) => TodoItem(
    id: id,
    title: title,
    status: status,
    priority: priority,
    project: project,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
