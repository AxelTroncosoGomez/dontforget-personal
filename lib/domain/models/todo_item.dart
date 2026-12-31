class TodoItem {
  const TodoItem({
    required this.id,
    required this.title,
    required this.completed,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;

  TodoItem copyWith({
    String? title,
    bool? completed,
    DateTime? updatedAt,
  }) {
    return TodoItem(
      id: id,
      title: title ?? this.title,
      completed: completed ?? this.completed,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
