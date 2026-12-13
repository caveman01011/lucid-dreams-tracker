import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../capture/recorder_service.dart';
import 'theme_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pref = ref.watch(themePreferenceProvider);
    final controller = ref.read(themePreferenceProvider.notifier);
    final quality = ref.watch(audioQualityProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _Header('Theme'),
          RadioGroup<ThemePreference>(
            groupValue: pref,
            onChanged: (v) => v == null ? null : controller.set(v),
            child: const Column(
              children: [
                RadioListTile(
                  value: ThemePreference.system,
                  title: Text('System'),
                  subtitle: Text('Daydream in light mode, Dusk in dark mode'),
                ),
                RadioListTile(
                  value: ThemePreference.dusk,
                  title: Text('Always Dusk'),
                ),
                RadioListTile(
                  value: ThemePreference.daydream,
                  title: Text('Always Daydream'),
                ),
              ],
            ),
          ),
          const _Header('Voice notes'),
          RadioGroup<AudioQuality>(
            groupValue: quality,
            onChanged: (v) => v == null
                ? null
                : ref.read(audioQualityProvider.notifier).set(v),
            child: const Column(
              children: [
                RadioListTile(
                  value: AudioQuality.standard,
                  title: Text('Standard'),
                  subtitle: Text('64 kbps .m4a · about 0.5 MB per minute'),
                ),
                RadioListTile(
                  value: AudioQuality.high,
                  title: Text('High'),
                  subtitle: Text('128 kbps .m4a · about 1 MB per minute'),
                ),
              ],
            ),
          ),
          const _Header('Lucid dreaming'),
          ListTile(
            leading: const Icon(Icons.visibility_outlined),
            title: const Text('Reality checks'),
            subtitle: const Text('Reminders to ask "Am I dreaming?"'),
            onTap: () => context.go('/settings/reality-checks'),
          ),
          const _Header('Data'),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: const Text('Recently deleted'),
            subtitle: const Text('Restore dreams deleted in the last 30 days'),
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
