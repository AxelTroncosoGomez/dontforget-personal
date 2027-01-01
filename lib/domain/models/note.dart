class Note {
  const Note({this.id, required this.text, required this.updatedAt});

  final int? id;
  final String text;
  final DateTime updatedAt;

  static final _tag = RegExp(r'#([\p{L}\p{N}_-]+)', unicode: true);

  /// Words written with # inside the text, without repeating them.
  Set<String> get tags => {
    for (final match in _tag.allMatches(text)) match[1]!.toLowerCase(),
  };
}
