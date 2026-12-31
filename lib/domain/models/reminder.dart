enum ReminderRepeat {
  none('No se repite'),
  daily('Todos los dias'),
  weekly('Todas las semanas'),
  monthly('Todos los meses');

  const ReminderRepeat(this.label);

  final String label;
}

/// pending: still to come. fired: already notified. done: marked as ready.
enum ReminderState { pending, fired, done }

class Reminder {
  const Reminder({
    this.id,
    required this.text,
    required this.due,
    this.repeat = ReminderRepeat.none,
    this.state = ReminderState.pending,
    this.snoozedUntil,
  });

  final int? id;
  final String text;
  final DateTime due;
  final ReminderRepeat repeat;
  final ReminderState state;
  final DateTime? snoozedUntil;

  bool get isUpcoming => state == ReminderState.pending || snoozedUntil != null;

  /// When the phone will notify next.
  DateTime get nextAt {
    final snoozed = snoozedUntil;
    if (snoozed == null) {
      return due;
    }
    return state == ReminderState.pending && due.isBefore(snoozed)
        ? due
        : snoozed;
  }
}
