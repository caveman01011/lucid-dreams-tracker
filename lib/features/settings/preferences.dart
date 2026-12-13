import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/repositories/settings_repository.dart';
import 'theme_controller.dart';

/// Live value of one `app_meta` setting.
final settingProvider = StreamProvider.family<String?, String>(
  (ref, key) => ref.watch(settingsRepositoryProvider).watch(key),
);

/// Where the app opens (spec §4.9): journal (default), record or write.
enum StartScreen {
  journal('Journal'),
  record('Record'),
  write('Write');

  const StartScreen(this.label);
  final String label;

  static StartScreen parse(String? raw) => StartScreen.values.firstWhere(
    (v) => v.name == raw,
    orElse: () => StartScreen.journal,
  );
}

/// Ember applies on capture between 05:00 and 08:00 (design system §2.2).
bool isEmberWindow(DateTime now) => now.hour >= 5 && now.hour < 8;

final emberNowProvider = Provider<bool>((ref) {
  final on =
      ref.watch(settingProvider(SettingsKeys.emberAtWake)).value == 'true';
  return on && isEmberWindow(ref.watch(clockProvider)());
});
