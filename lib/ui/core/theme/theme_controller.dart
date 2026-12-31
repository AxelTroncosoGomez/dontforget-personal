import 'package:flutter/material.dart';

import '../../../data/repositories/settings_repository.dart';

class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController(this._settings) : super(ThemeMode.system);

  static const _key = 'theme';

  final SettingsRepository _settings;

  /// Follows the phone until the user picks a theme.
  Future<void> load() async {
    try {
      value = switch (await _settings.read(_key)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (error) {
      debugPrint('could not read the theme: $error');
    }
  }

  Future<void> toggleFrom(Brightness current) async {
    value = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    try {
      await _settings.write(_key, value.name);
    } catch (error) {
      debugPrint('could not store the theme: $error');
    }
  }
}
