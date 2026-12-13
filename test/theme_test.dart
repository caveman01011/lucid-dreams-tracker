import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/core/theme/app_theme.dart';
import 'package:lucidtracker/core/theme/color_schemes.dart';
import 'package:lucidtracker/core/theme/dream_colors.dart';
import 'package:material_ui/material_ui.dart';

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final sky in DreamSky.values) {
    group(sky.name, () {
      final cs = schemeFor(sky);
      final pairs = {
        'primary': (cs.onPrimary, cs.primary),
        'secondary': (cs.onSecondary, cs.secondary),
        'tertiary': (cs.onTertiary, cs.tertiary),
        'error': (cs.onError, cs.error),
        'surface': (cs.onSurface, cs.surface),
        'surfaceVariant': (cs.onSurfaceVariant, cs.surfaceContainer),
        'primaryContainer': (cs.onPrimaryContainer, cs.primaryContainer),
        'tertiaryContainer': (cs.onTertiaryContainer, cs.tertiaryContainer),
      };
      for (final e in pairs.entries) {
        test('${e.key} pair meets WCAG AA', () {
          expect(contrast(e.value.$1, e.value.$2), greaterThanOrEqualTo(4.5));
        });
      }

      test('theme exposes DreamColors', () {
        final theme = buildTheme(sky);
        expect(theme.extension<DreamColors>(), isNotNull);
        expect(theme.colorScheme.tertiary, cs.tertiary);
      });
    });
  }
}
