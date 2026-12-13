import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/dream_colors.dart';
import '../../core/theme/tokens.dart';
import '../reminders/reminder_schedule.dart';

/// Onboarding (spec §4.8): three screens at most, all skippable. The mic
/// permission is not asked here; it's asked on the first Record tap.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;
  bool _reminder = false;
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 30);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish([String to = '/journal']) async {
    await ref.read(onboardingDoneProvider.notifier).complete();
    if (mounted) context.go(to);
  }

  Future<void> _setReminder(bool on) async {
    var enabled = on;
    if (on) {
      final granted = await ref
          .read(notificationsProvider)
          .requestPermission()
          .catchError((_) => false);
      enabled = granted;
      if (!granted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notifications are off. You can allow them later.'),
          ),
        );
      }
    }
    setState(() => _reminder = enabled);
    await ref
        .read(reminderServiceProvider)
        .configure(enabled: enabled, hour: _time.hour, minute: _time.minute);
  }

  @override
  Widget build(BuildContext context) {
    final dream = context.dream;
    final text = Theme.of(context).textTheme;
    const onSky = Color(0xFFF2EAF5);
    final pages = [
      _Page(
        accent: 'welcome, dreamer',
        title: 'Remember your dreams',
        body:
            'Lucid dreaming starts with dream recall, and recall grows when you '
            'record every dream as soon as you wake up. Voice or text, one tap.',
      ),
      _Page(
        accent: 'every morning',
        title: 'A gentle reminder',
        body:
            'One notification a day, skipped when you’ve already recorded. '
            'Everything stays on this phone.',
        child: Column(
          children: [
            SwitchListTile(
              title: const Text(
                'Morning reminder',
                style: TextStyle(color: onSky),
              ),
              value: _reminder,
              onChanged: _setReminder,
            ),
            ListTile(
              enabled: _reminder,
              title: const Text('Time', style: TextStyle(color: onSky)),
              trailing: Text(
                formatTimeOfDay(_time.hour, _time.minute),
                style: text.titleMedium?.copyWith(color: onSky),
              ),
              onTap: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: _time,
                );
                if (t == null) return;
                setState(() => _time = t);
                await _setReminder(_reminder);
              },
            ),
          ],
        ),
      ),
      _Page(
        accent: 'one tap away',
        title: 'Add the widget',
        body: Platform.isIOS
            ? 'Touch and hold your home screen, tap +, search “Lucid Dreams” '
                  'and add the widget. Record from it the moment you wake up.'
            : 'Touch and hold your home screen, tap Widgets, find “Lucid '
                  'Dreams” and drag it out. Record from it the moment you wake up.',
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: onSky),
          onPressed: () => _finish('/settings/import-export/import'),
          icon: const Icon(Icons.file_download_outlined),
          label: const Text('Import from Google Keep'),
        ),
      ),
    ];

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: dream.sky),
        // A night scrim keeps light text readable over the bright lower
        // part of the sky gradient (WCAG AA contrast).
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x330B0A1F), Color(0xB30B0A1F)],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: onSky),
                    onPressed: _finish,
                    child: const Text('Skip'),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: pages,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(Space.xl),
                  child: Row(
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: onSky.withValues(
                              alpha: i == _page ? 1 : 0.35,
                            ),
                          ),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _page == pages.length - 1
                            ? _finish
                            : () => _pages.nextPage(
                                duration: MotionDurations.medium,
                                curve: Curves.easeOutCubic,
                              ),
                        child: Text(
                          _page == pages.length - 1 ? 'Start' : 'Next',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.accent,
    required this.title,
    required this.body,
    this.child,
  });

  final String accent;
  final String title;
  final String body;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    const onSky = Color(0xFFF2EAF5);
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: Space.xl),
      children: [
        const SizedBox(height: Space.xxxl),
        Text(accent, style: context.dream.accent.copyWith(color: onSky)),
        const SizedBox(height: Space.md),
        Text(title, style: text.displaySmall?.copyWith(color: onSky)),
        const SizedBox(height: Space.lg),
        Text(body, style: text.bodyLarge?.copyWith(color: onSky)),
        if (child != null) ...[const SizedBox(height: Space.xl), child!],
      ],
    );
  }
}
