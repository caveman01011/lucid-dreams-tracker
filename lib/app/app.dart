import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/color_schemes.dart';
import '../data/repositories/settings_repository.dart';
import '../features/reminders/reminder_service.dart';
import '../features/settings/theme_controller.dart';
import '../features/widget_bridge/widget_bridge.dart';
import 'launch_actions.dart';
import 'providers.dart';
import 'router.dart';

class DreamApp extends ConsumerStatefulWidget {
  const DreamApp({super.key});

  @override
  ConsumerState<DreamApp> createState() => _DreamAppState();
}

class _DreamAppState extends ConsumerState<DreamApp> {
  WidgetBridge? _bridge;
  LaunchActions? _launch;
  ReminderService? _reminders;

  @override
  void initState() {
    super.initState();
    if (ref.read(platformIntegrationsProvider)) {
      final settings = SettingsRepository(ref.read(databaseProvider));
      _launch = LaunchActions(
        ref.read(routerProvider),
        notifications: ref.read(notificationsProvider),
        startScreen: () async => ref.read(onboardingDoneProvider)
            ? settings.read(SettingsKeys.startScreen)
            : null,
      )..start();
      final reminders = ref.read(reminderServiceProvider)..start();
      _reminders = reminders;
    }
    _bridge = WidgetBridge(
      repository: ref.read(dreamRepositoryProvider),
      host: ref.read(widgetHostProvider),
      clock: ref.read(clockProvider),
      theme: _widgetTheme,
    )..start();
  }

  String _widgetTheme() {
    final pref = ref.read(themePreferenceProvider);
    return switch (pref) {
      ThemePreference.dusk => 'dusk',
      ThemePreference.daydream => 'daydream',
      ThemePreference.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.light
            ? 'daydream'
            : 'dusk',
    };
  }

  @override
  void dispose() {
    _bridge?.stop();
    _launch?.dispose();
    _reminders?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pref = ref.watch(themePreferenceProvider);
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Lucid Dreams',
      debugShowCheckedModeBanner: false,
      // Dusk (dark) is the default; Daydream follows the system light setting.
      theme: buildTheme(
        pref == ThemePreference.dusk ? DreamSky.dusk : DreamSky.daydream,
      ),
      darkTheme: buildTheme(
        pref == ThemePreference.daydream ? DreamSky.daydream : DreamSky.dusk,
      ),
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}
