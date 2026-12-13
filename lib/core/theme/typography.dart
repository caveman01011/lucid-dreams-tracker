import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Font families (design system §3). The owner's personal-use fonts are never
/// committed; a personal build can opt in with `--dart-define=PRIVATE_FONTS=true`
/// after placing the files in `assets/fonts/private/` and declaring them in a
/// local pubspec font block. Every other build uses the OFL release fonts.
abstract final class FontFamilies {
  static const _private = bool.fromEnvironment('PRIVATE_FONTS');

  static const display = _private ? 'Lucid Dream' : 'Bagel Fat One';
  static const headline = _private ? 'Forever Dreaming' : 'Fredoka';
  static const ui = 'Fredoka';
  static const accent = _private ? 'Forever Dreaming Script' : 'Sacramento';
  static const mono = 'DM Mono';

  static String forRole(String role) => switch (role) {
    'display' => display,
    'headline' => headline,
    'accent' => accent,
    'mono' => mono,
    _ => ui,
  };
}

TextStyle styleFor(TypeSpec s, Color color) {
  final weight = FontWeight.values.firstWhere(
    (w) => w.value == s.weight,
    orElse: () => FontWeight.w400,
  );
  return TextStyle(
    fontFamily: FontFamilies.forRole(s.family),
    fontSize: s.size,
    height: s.lineHeight / s.size,
    fontWeight: weight,
    // Fredoka ships as a variable font, so drive the weight axis directly.
    fontVariations: [FontVariation.weight(s.weight.toDouble())],
    letterSpacing: s.tracking,
    color: color,
  );
}

TextTheme buildTextTheme(ColorScheme cs) {
  final c = cs.onSurface;
  return TextTheme(
    displayLarge: styleFor(TypeScale.displayLarge, c),
    displayMedium: styleFor(TypeScale.displayMedium, c),
    displaySmall: styleFor(TypeScale.displaySmall, c),
    headlineLarge: styleFor(TypeScale.headlineLarge, c),
    headlineMedium: styleFor(TypeScale.headlineMedium, c),
    headlineSmall: styleFor(TypeScale.headlineSmall, c),
    titleLarge: styleFor(TypeScale.titleLarge, c),
    titleMedium: styleFor(TypeScale.titleMedium, c),
    titleSmall: styleFor(TypeScale.titleSmall, c),
    bodyLarge: styleFor(TypeScale.bodyLarge, c),
    bodyMedium: styleFor(TypeScale.bodyMedium, c),
    bodySmall: styleFor(TypeScale.bodySmall, c),
    labelLarge: styleFor(TypeScale.labelLarge, c),
    labelMedium: styleFor(TypeScale.labelMedium, c),
    labelSmall: styleFor(TypeScale.labelSmall, c),
  );
}
