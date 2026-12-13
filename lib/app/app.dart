import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/color_schemes.dart';
import '../features/settings/theme_controller.dart';
import 'router.dart';

class DreamApp extends ConsumerWidget {
  const DreamApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
