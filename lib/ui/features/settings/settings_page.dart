import 'package:flutter/material.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const version = '1.3.0';

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: const [
        ListTile(title: Text('Version'), subtitle: Text(version)),
        Divider(),
        ListTile(title: Text('Sitio'), subtitle: Text('dont4get.fyi')),
        Divider(),
        ListTile(
          title: Text('Tus datos'),
          subtitle: Text(
            'Se guardan en este telefono. Si desinstalas la app, puedes perderlos.',
          ),
        ),
      ],
    );
  }
}
