import 'package:flutter/material.dart';

enum Section {
  home('Inicio', Icons.home_outlined, Icons.home),
  ledger(
    'Gastos globales',
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_wallet,
  ),
  bills('Pagos del mes', Icons.receipt_long_outlined, Icons.receipt_long),
  todo('TODO', Icons.checklist_outlined, Icons.checklist),
  notes('Notas', Icons.sticky_note_2_outlined, Icons.sticky_note_2),
  reminders('Recordatorios', Icons.notifications_outlined, Icons.notifications),
  clock('Timer y Cronometro', Icons.timer_outlined, Icons.timer),
  calls('Llamadas', Icons.phone_disabled_outlined, Icons.phone_disabled),
  settings('Ajustes', Icons.settings_outlined, Icons.settings);

  const Section(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
