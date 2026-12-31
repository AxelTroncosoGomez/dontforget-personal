import 'package:flutter/material.dart';

import '../../../domain/models/month.dart';
import '../format/dates.dart';

class MonthBar extends StatelessWidget {
  const MonthBar({super.key, required this.month, required this.onChanged});

  final Month month;
  final ValueChanged<Month> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Mes anterior',
            onPressed: () => onChanged(month.previous),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              month.label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Mes siguiente',
            onPressed: () => onChanged(month.next),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}
