import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/color_schemes.dart';
import 'preferences.dart';

/// Applies the dim Ember theme to capture routes during the wake-up window
/// when the user turned on "Ember mode at wake-up" (design system §2.2).
class EmberAtWake extends ConsumerWidget {
  const EmberAtWake({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(emberNowProvider)) return child;
    return Theme(data: buildTheme(DreamSky.ember), child: child);
  }
}
