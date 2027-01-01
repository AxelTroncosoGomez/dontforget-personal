import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// One row of options that scrolls sideways. Null means no filter.
class FilterChips extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.allLabel,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.prefix = '',
  });

  final String allLabel;
  final String prefix;
  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.pagePadding),
        child: Row(
          children: [
            for (final option in [null, ...options])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(option == null ? allLabel : '$prefix$option'),
                  selected: option == selected,
                  showCheckmark: false,
                  onSelected: (_) => onSelected(option),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
