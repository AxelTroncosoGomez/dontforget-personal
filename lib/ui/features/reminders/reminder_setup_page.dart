import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/dialogs.dart';
import 'reminders_view_model.dart';

/// Guides the user through the phone settings that reminders depend on.
class ReminderSetupPage extends StatelessWidget {
  const ReminderSetupPage({super.key, required this.viewModel});

  final RemindersViewModel viewModel;

  Future<void> _test(BuildContext context) async {
    try {
      await viewModel.scheduleTest();
      if (context.mounted) {
        showMessage(
          context,
          'Listo. Cierra D4G ahora: el aviso llega en 1 minuto.',
        );
      }
    } catch (error) {
      debugPrint('could not schedule the test: $error');
      if (context.mounted) {
        showMessage(context, 'No se pudo crear la prueba.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Avisos con D4G cerrada')),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final access = viewModel.background;
          final steps = [
            if (!viewModel.notificationsEnabled)
              _Step(
                title: 'Permite las notificaciones',
                text: 'Estan bloqueadas, asi que ningun aviso puede aparecer.',
                action: 'Permitir',
                onPressed: viewModel.openNotificationSettings,
              ),
            if (access.needsAutostart)
              _Step(
                title: 'Activa el inicio automatico',
                text:
                    'Busca D4G en la lista y activalo. Sin esto, tu telefono '
                    'borra los avisos al cerrar la app.',
                action: 'Abrir lista',
                onPressed: viewModel.openAutostart,
              ),
            _Step(
              title: 'Quita el ahorro de bateria',
              text: access.batteryUnrestricted
                  ? 'D4G ya puede avisar con la pantalla apagada.'
                  : 'Deja que D4G avise aunque el telefono este en reposo.',
              action: 'Permitir',
              onPressed: access.batteryUnrestricted
                  ? null
                  : viewModel.requestBattery,
            ),
            if (access.needsAutostart)
              _Step(
                title: 'Revisa el ahorro de bateria de D4G',
                text:
                    'En la informacion de la app, entra a Ahorro de bateria y '
                    'elige Sin restricciones.',
                action: 'Abrir informacion',
                onPressed: viewModel.openAppDetails,
              ),
            _Step(
              title: 'Haz la prueba',
              text:
                  'Crea un aviso para 1 minuto mas. Cierra D4G desde las apps '
                  'recientes y espera a que suene.',
              action: 'Probar ahora',
              onPressed: () => _test(context),
            ),
          ];
          return Scrollbar(
            child: ListView.separated(
              padding: EdgeInsets.only(
                top: 8,
                bottom: BottomPadding.of(context),
              ),
              itemCount: steps.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (_, index) => steps[index],
            ),
          );
        },
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.title,
    required this.text,
    required this.action,
    required this.onPressed,
  });

  final String title;
  final String text;
  final String action;

  /// Null when this step is already done.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.pagePadding,
        vertical: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          if (onPressed == null)
            Row(
              children: [
                Icon(Icons.check, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Listo',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            )
          else
            OutlinedButton(onPressed: onPressed, child: Text(action)),
        ],
      ),
    );
  }
}
