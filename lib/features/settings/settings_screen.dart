import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/utils/formatting.dart';
import '../../data/repositories/settings_repository.dart';
import '../capture/recorder_service.dart';
import '../import_export/export_actions.dart';
import '../reminders/reminder_schedule.dart';
import 'preferences.dart';
import 'theme_controller.dart';

/// Settings (spec §4.9).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late Future<int> _storage = ref.read(dataServiceProvider).storageBytes();

  SettingsRepository get _settings => ref.read(settingsRepositoryProvider);

  void _refreshStorage() {
    final next = ref.read(dataServiceProvider).storageBytes();
    setState(() {
      _storage = next;
    });
  }

  Future<void> _setReminder(bool on) async {
    final reminders = ref.read(reminderServiceProvider);
    if (on) {
      final granted = await ref
          .read(notificationsProvider)
          .requestPermission()
          .catchError((_) => false);
      if (!granted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Notifications are off for Lucid Dreams. '
              'Turn them on in system settings to get reminders.',
            ),
          ),
        );
        return;
      }
    }
    await reminders.configure(enabled: on);
  }

  Future<void> _pickReminderTime(String? current) async {
    final (h, m) = parseTimeOfDay(current);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: h, minute: m),
      helpText: 'Remind me at',
    );
    if (picked == null) return;
    await ref
        .read(reminderServiceProvider)
        .configure(
          enabled:
              ref.read(settingProvider(SettingsKeys.reminderEnabled)).value ==
              'true',
          hour: picked.hour,
          minute: picked.minute,
        );
  }

  Future<void> _deleteAll() async {
    final ok = await showAdaptiveDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAllDialog(),
    );
    if (ok != true) return;
    await ref.read(dataServiceProvider).deleteAll();
    await ref.read(reminderServiceProvider).reschedule();
    if (!mounted) return;
    _refreshStorage();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('All dreams were deleted')));
  }

  @override
  Widget build(BuildContext context) {
    final pref = ref.watch(themePreferenceProvider);
    final controller = ref.read(themePreferenceProvider.notifier);
    final quality = ref.watch(audioQualityProvider);
    final reminderOn =
        ref.watch(settingProvider(SettingsKeys.reminderEnabled)).value ==
        'true';
    final reminderTime = ref
        .watch(settingProvider(SettingsKeys.reminderTime))
        .value;
    final (rh, rm) = parseTimeOfDay(reminderTime);
    final start = StartScreen.parse(
      ref.watch(settingProvider(SettingsKeys.startScreen)).value,
    );
    final ember =
        ref.watch(settingProvider(SettingsKeys.emberAtWake)).value == 'true';
    final lastExport = ref.watch(lastExportProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _Header('Morning reminder'),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Remind me to record'),
            subtitle: const Text('Skipped on mornings you already recorded'),
            value: reminderOn,
            onChanged: _setReminder,
          ),
          ListTile(
            leading: const Icon(Icons.schedule_rounded),
            title: const Text('Reminder time'),
            subtitle: Text(
              DateFormat.jm().format(DateTime(2000, 1, 1, rh, rm)),
            ),
            enabled: reminderOn,
            onTap: () => _pickReminderTime(reminderTime),
          ),
          const _Header('Open the app on'),
          RadioGroup<StartScreen>(
            groupValue: start,
            onChanged: (v) => v == null
                ? null
                : _settings.write(SettingsKeys.startScreen, v.name),
            child: Column(
              children: [
                for (final s in StartScreen.values)
                  RadioListTile(value: s, title: Text(s.label)),
              ],
            ),
          ),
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
          SwitchListTile(
            title: const Text('Ember mode at wake-up'),
            subtitle: const Text(
              'Dim, warm colours when recording between 5 and 8 AM',
            ),
            value: ember,
            onChanged: (v) => _settings.write(SettingsKeys.emberAtWake, '$v'),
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
            leading: const Icon(Icons.import_export_rounded),
            title: const Text('Import & export'),
            subtitle: Text(
              lastExport == null
                  ? 'Never backed up'
                  : 'Last export ${DateFormat.yMMMd().format(lastExport)}',
            ),
            onTap: () => context.go('/settings/import-export'),
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: const Text('Recently deleted'),
            subtitle: const Text('Restore dreams deleted in the last 30 days'),
            onTap: () => context.go('/settings/trash'),
          ),
          FutureBuilder<int>(
            future: _storage,
            builder: (context, snap) => ListTile(
              leading: const Icon(Icons.sd_storage_outlined),
              title: const Text('Storage used'),
              subtitle: Text(
                snap.hasData ? formatBytes(snap.data!) : 'Calculating…',
              ),
              onTap: _refreshStorage,
            ),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_forever_outlined,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              'Delete all data',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            subtitle: const Text('Every dream and voice note on this phone'),
            onTap: _deleteAll,
          ),
          const _Header('About'),
          ListTile(
            leading: const Icon(Icons.phone_android_rounded),
            title: const Text('Privacy'),
            subtitle: const Text(
              'Dreams and voice notes are stored on this device only. '
              'Nothing is uploaded, and the app has no account or analytics.',
            ),
            onTap: () => showAdaptiveDialog<void>(
              context: context,
              builder: (context) => AlertDialog.adaptive(
                title: const Text('Privacy'),
                content: const Text(_privacyStatement),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('OK'),
                  ),
                ],
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: const Text('About Lucid Dreams'),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'Lucid Dreams',
              applicationLegalese:
                  'A private dream journal. Fonts are licensed under the '
                  'SIL Open Font License.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Licenses'),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Lucid Dreams',
            ),
          ),
        ],
      ),
    );
  }
}

const _privacyStatement =
    'Lucid Dreams keeps your journal in the app\'s private storage on this '
    'phone. There is no cloud database, no account, no analytics and no '
    'advertising.\n\n'
    'Dreams leave the phone only when you export, share or back them up '
    'yourself. Reminders are scheduled on the device.\n\n'
    'The microphone is used only while you record a voice note.';

class _DeleteAllDialog extends StatefulWidget {
  const _DeleteAllDialog();

  @override
  State<_DeleteAllDialog> createState() => _DeleteAllDialogState();
}

class _DeleteAllDialogState extends State<_DeleteAllDialog> {
  var _typed = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Delete all data?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'This permanently deletes every dream, voice note and attachment '
          'on this phone. Export a backup first if you want to keep them.\n\n'
          'Type DELETE to confirm.',
        ),
        const SizedBox(height: 12),
        TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'DELETE'),
          onChanged: (v) => setState(() => _typed = v.trim()),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.error,
          foregroundColor: Theme.of(context).colorScheme.onError,
        ),
        onPressed: _typed == 'DELETE'
            ? () => Navigator.pop(context, true)
            : null,
        child: const Text('Delete everything'),
      ),
    ],
  );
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
