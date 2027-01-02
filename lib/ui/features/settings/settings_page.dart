import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/notice.dart';
import '../../core/widgets/section_title.dart';
import 'settings_view_model.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.viewModel,
    required this.onOpenReminderSetup,
  });

  static const version = '1.6.1';

  final SettingsViewModel viewModel;
  final VoidCallback onOpenReminderSetup;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => ListView(
        children: [
          if (!viewModel.notificationsEnabled)
            Notice(
              text: 'Las notificaciones estan bloqueadas.',
              isError: true,
              actionLabel: 'Permitir',
              onAction: viewModel.openNotificationSettings,
            ),
          const SectionTitle('Pagos del mes'),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppTheme.pagePadding,
            ),
            title: const Text('Avisar pagos pendientes'),
            subtitle: const Text(
              'El ultimo dia del mes, el dia 1 y el dia 2 si hay atraso',
            ),
            value: viewModel.billAlerts,
            onChanged: viewModel.setBillAlerts,
          ),
          if (viewModel.billAlerts)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                12,
                AppTheme.pagePadding,
                20,
              ),
              child: TimeField(
                label: 'Hora del aviso',
                value: viewModel.billAlertsTime,
                onChanged: viewModel.setBillAlertsTime,
              ),
            ),
          const Divider(),
          const SectionTitle('Resumen y tareas'),
          const ListTile(
            title: Text('Resumen'),
            subtitle: Text('Tareas, recordatorios, pagos y compras recientes'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.pagePadding,
            ),
            child: Wrap(
              spacing: 8,
              children: [
                for (final frequency in SummaryFrequency.values)
                  ChoiceChip(
                    label: Text(frequency.label),
                    selected: frequency == viewModel.summary,
                    showCheckmark: false,
                    onSelected: (_) => viewModel.setSummary(frequency),
                  ),
              ],
            ),
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppTheme.pagePadding,
            ),
            title: const Text('Preguntar por tareas olvidadas'),
            subtitle: const Text('Las de prioridad alta sin cambios en 5 dias'),
            value: viewModel.staleTasks,
            onChanged: viewModel.setStaleTasks,
          ),
          if (viewModel.staleTasks || viewModel.summary != SummaryFrequency.off)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                12,
                AppTheme.pagePadding,
                20,
              ),
              child: TimeField(
                label: 'Hora del resumen',
                value: viewModel.digestTime,
                onChanged: viewModel.setDigestTime,
              ),
            ),
          const Divider(),
          ListTile(
            onTap: widget.onOpenReminderSetup,
            title: const Text('Avisos con D4G cerrada'),
            subtitle: const Text('Revisa los permisos y haz una prueba'),
            trailing: const Icon(Icons.chevron_right),
          ),
          const Divider(),
          const SectionTitle('Acerca de'),
          const ListTile(
            title: Text('Version'),
            subtitle: Text(SettingsPage.version),
          ),
          const ListTile(title: Text('Sitio'), subtitle: Text('dont4get.fyi')),
          const ListTile(
            title: Text('Tus datos'),
            subtitle: Text(
              'Se guardan en este telefono. Si desinstalas la app, puedes perderlos.',
            ),
          ),
        ],
      ),
    );
  }
}
