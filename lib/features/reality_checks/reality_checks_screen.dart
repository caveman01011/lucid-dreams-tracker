import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'reality_check_catalog.dart';
import 'reality_check_config.dart';
import 'reality_checks_controller.dart';

/// Settings > Reality checks (docs/REALITY_CHECKS.md §3).
class RealityChecksScreen extends ConsumerStatefulWidget {
  const RealityChecksScreen({super.key});

  @override
  ConsumerState<RealityChecksScreen> createState() =>
      _RealityChecksScreenState();
}

class _RealityChecksScreenState extends ConsumerState<RealityChecksScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Permissions are granted in system Settings; re-check when we're back.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(realityChecksProvider.notifier).refreshStatus(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(realityChecksProvider);
    final controller = ref.read(realityChecksProvider.notifier);
    final config = s.config;
    return Scaffold(
      appBar: AppBar(title: const Text('Reality checks')),
      body: !s.loaded
          ? const Center(child: CircularProgressIndicator.adaptive())
          : ListView(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    'A reality check is a moment where you ask "Am I '
                    'dreaming?", really question it, and test it expecting '
                    'it to work. Do it often while awake and the habit '
                    'follows you into your dreams.',
                  ),
                ),
                SwitchListTile.adaptive(
                  title: const Text('Remind me to do reality checks'),
                  value: config.enabled,
                  onChanged: controller.setEnabled,
                ),
                if (s.needsNotifications)
                  _Warning(
                    text: 'Notifications are off, so reminders can\'t show.',
                    action: 'Allow',
                    onPressed: controller.requestNotifications,
                  ),
                if (config.enabled) ...[
                  const _Header('My reality checks'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final k in RealityCheckKind.values)
                          FilterChip(
                            avatar: Icon(k.icon),
                            label: Text(k.reliable ? k.label : '${k.label} *'),
                            selected: config.checks.contains(k),
                            onSelected: (on) => controller.setCheck(k, on),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      'Pick 2 or 3, including at least one that needs nothing '
                      'around you, like your hands. * Less reliable: switches '
                      'and text sometimes work normally in dreams.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const _Header('When something happens'),
                  if (s.status.triggersSupported) ...[
                    for (final t in RealityTrigger.values)
                      CheckboxListTile(
                        title: Text(t.label),
                        subtitle: Text(t.description),
                        value: config.triggers.contains(t),
                        onChanged: (on) => _toggleTrigger(t, on ?? false),
                      ),
                    if (s.needsListenerAccess)
                      _Warning(
                        text:
                            'Needs notification access to notice calls '
                            'and messages.',
                        action: 'Open settings',
                        onPressed: controller.openListenerSettings,
                      ),
                  ] else
                    const ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('Not available on this phone'),
                      subtitle: Text(
                        'iPhone doesn\'t let apps notice calls or messages '
                        'from other apps. Random reminders below work '
                        'instead.',
                      ),
                    ),
                  const _Header('Random reminders'),
                  ListTile(
                    title: Text(
                      config.randomPerDay == 0
                          ? 'Off'
                          : '${config.randomPerDay} a day',
                    ),
                    subtitle: Slider(
                      value: config.randomPerDay.toDouble(),
                      max: RealityCheckConfig.maxRandomPerDay.toDouble(),
                      divisions: RealityCheckConfig.maxRandomPerDay,
                      label: '${config.randomPerDay}',
                      onChanged: (v) => controller.update(
                        config.copyWith(randomPerDay: v.round()),
                      ),
                    ),
                  ),
                  const _Header('Active hours'),
                  ListTile(
                    leading: const Icon(Icons.wb_sunny_outlined),
                    title: const Text('From'),
                    trailing: Text(_format(context, config.windowStartMinute)),
                    onTap: () => _pickTime(
                      config.windowStartMinute,
                      (m) => controller.update(
                        config.copyWith(windowStartMinute: m),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.bedtime_outlined),
                    title: const Text('Until'),
                    trailing: Text(_format(context, config.windowEndMinute)),
                    onTap: () => _pickTime(
                      config.windowEndMinute,
                      (m) => controller.update(
                        config.copyWith(windowEndMinute: m),
                      ),
                    ),
                  ),
                  const _Header('At most one every'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedButton<int>(
                      segments: [
                        for (final m in RealityCheckConfig.cooldownChoices)
                          ButtonSegment(
                            value: m,
                            label: Text(m < 60 ? '$m min' : '${m ~/ 60} h'),
                          ),
                      ],
                      selected: {config.cooldownMinutes},
                      onSelectionChanged: (v) => controller.update(
                        config.copyWith(cooldownMinutes: v.first),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      'Keeps a busy group chat from turning into a flood of '
                      'reminders.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Try one now'),
                      onPressed: _tryNow,
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Future<void> _toggleTrigger(RealityTrigger trigger, bool on) async {
    final s = ref.read(realityChecksProvider);
    final controller = ref.read(realityChecksProvider.notifier);
    if (!on || s.status.listenerAccess) {
      await controller.setTrigger(trigger, on);
      return;
    }
    // Prominent disclosure before sending the user to system Settings
    // (Play User Data policy).
    final agreed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const _AccessDisclosure(),
    );
    if (agreed != true) return;
    await controller.setTrigger(trigger, true);
    await controller.openListenerSettings();
  }

  Future<void> _tryNow() async {
    final shown = await ref.read(realityChecksProvider.notifier).tryNow();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          shown ? 'Check your notifications.' : 'Allow notifications first.',
        ),
      ),
    );
  }

  Future<void> _pickTime(int minute, void Function(int) onPicked) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (picked != null) onPicked(picked.hour * 60 + picked.minute);
  }

  static String _format(BuildContext context, int minute) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
}

class _AccessDisclosure extends StatelessWidget {
  const _AccessDisclosure();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Notice calls and messages',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const Text(
              'To remind you when a call or message arrives, Android needs '
              'you to turn on Notification access for Lucid Dreams.',
            ),
            const SizedBox(height: 12),
            const Text(
              '• The app only sees which app sent a notification, such as '
              'WhatsApp or Phone.\n'
              '• It never reads who it\'s from or what it says.\n'
              '• Nothing is stored or sent anywhere. It all stays on this '
              'phone.',
            ),
            const SizedBox(height: 12),
            Text(
              'On the next screen, switch on Lucid Dreams. If the switch is '
              'greyed out, open App info, tap ⋮ and choose "Allow restricted '
              'settings" first.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Not now'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Continue'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning({
    required this.text,
    required this.action,
    required this.onPressed,
  });

  final String text;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: scheme.errorContainer,
      child: ListTile(
        leading: Icon(
          Icons.warning_amber_rounded,
          color: scheme.onErrorContainer,
        ),
        title: Text(text, style: TextStyle(color: scheme.onErrorContainer)),
        trailing: TextButton(onPressed: onPressed, child: Text(action)),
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
