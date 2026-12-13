import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/repositories/settings_repository.dart';

/// Design system §2.2: System (Daydream in light, Dusk in dark), Always Dusk,
/// Always Daydream.
enum ThemePreference { system, dusk, daydream }

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

final themePreferenceProvider =
    NotifierProvider<ThemePreferenceController, ThemePreference>(
      ThemePreferenceController.new,
    );

class ThemePreferenceController extends Notifier<ThemePreference> {
  @override
  ThemePreference build() {
    _load();
    return ThemePreference.system;
  }

  Future<void> _load() async {
    final raw = await ref
        .read(settingsRepositoryProvider)
        .read(SettingsKeys.theme);
    final saved = ThemePreference.values.where((v) => v.name == raw);
    if (saved.isNotEmpty) state = saved.first;
  }

  Future<void> set(ThemePreference value) async {
    state = value;
    await ref
        .read(settingsRepositoryProvider)
        .write(SettingsKeys.theme, value.name);
  }
}
