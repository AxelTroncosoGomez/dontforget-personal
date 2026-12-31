enum RuleType {
  exact('exact', 'Numero exacto'),
  prefix('prefix', 'Empieza con'),
  wildcard('wildcard', 'Patron con *');

  const RuleType(this.wire, this.label);

  final String wire;
  final String label;

  static RuleType fromWire(Object? value) {
    return RuleType.values.firstWhere(
      (type) => type.wire == value,
      orElse: () => RuleType.exact,
    );
  }
}

class BlockRule {
  const BlockRule({required this.type, required this.pattern});

  final RuleType type;
  final String pattern;

  Map<String, String> toMap() => {'type': type.wire, 'pattern': pattern};

  factory BlockRule.fromMap(Map<Object?, Object?> map) {
    return BlockRule(
      type: RuleType.fromWire(map['type']),
      pattern: (map['pattern'] as String? ?? '').trim(),
    );
  }
}
