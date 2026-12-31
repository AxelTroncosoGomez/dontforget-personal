import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Bottom area for a form's main action. Stays above the keyboard.
class FormActionBar extends StatelessWidget {
  const FormActionBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          8,
          AppTheme.pagePadding,
          16,
        ),
        child: child,
      ),
    );
  }
}
