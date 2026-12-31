import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app_services.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  final services = AppServices();
  // Loaded first so the app does not flash the wrong theme.
  await services.theme.load();
  runApp(D4GApp(services: services));
}

class D4GApp extends StatelessWidget {
  const D4GApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: services.theme,
      builder: (context, themeMode, _) => MaterialApp(
        title: 'D4G',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        locale: const Locale('es', 'CL'),
        supportedLocales: const [Locale('es', 'CL')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AppShell(services: services),
      ),
    );
  }
}
