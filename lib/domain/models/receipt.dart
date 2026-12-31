class Receipt {
  const Receipt({required this.file, required this.name});

  /// Name of the private copy.
  final String file;

  /// Original name, shown to the user.
  final String name;

  static Receipt? fromRow(Map<String, Object?> row) {
    final file = row['receipt_file'] as String?;
    if (file == null) {
      return null;
    }
    return Receipt(file: file, name: row['receipt_name'] as String? ?? file);
  }

  static Map<String, Object?> toRow(Receipt? receipt) => {
    'receipt_file': receipt?.file,
    'receipt_name': receipt?.name,
  };

  @override
  bool operator ==(Object other) => other is Receipt && other.file == file;

  @override
  int get hashCode => file.hashCode;
}
