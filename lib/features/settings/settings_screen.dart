import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'theme_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pref = ref.watch(themePreferenceProvider);
    final controller = ref.read(themePreferenceProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: RadioGroup<ThemePreference>(
        groupValue: pref,
        onChanged: (v) => v == null ? null : controller.set(v),
        child: ListView(
          children: [
            const _Header('Theme'),
            const RadioListTile(
              value: ThemePreference.system,
              title: Text('System'),
              subtitle: Text('Daydream in light mode, Dusk in dark mode'),
            ),
            const RadioListTile(
              value: ThemePreference.dusk,
              title: Text('Always Dusk'),
            ),
            const RadioListTile(
              value: ThemePreference.daydream,
              title: Text('Always Daydream'),
            ),
            const _Header('Data'),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Recently deleted'),
              subtitle: const Text(
                'Restore dreams deleted in the last 30 days',
              ),
              onTap: () => context.go('/settings/trash'),
            ),
            const _Header('Privacy'),
            const ListTile(
              leading: Icon(Icons.phone_android_rounded),
              title: Text('Stored on this device only'),
              subtitle: Text(
                'Dreams and voice notes never leave your phone unless you export them.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Text(
      label.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}
