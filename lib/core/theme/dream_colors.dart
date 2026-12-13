import 'package:material_ui/material_ui.dart';

import 'color_schemes.dart';
import 'tokens.dart';

/// Everything not covered by [ColorScheme] (design system §2.3), plus the two
/// extra text styles from §3.1.
@immutable
class DreamColors extends ThemeExtension<DreamColors> {
  const DreamColors({
    required this.tagLucid,
    required this.tagVivid,
    required this.tagNightmare,
    required this.tagRecurring,
    required this.tagFragment,
    required this.meadow,
    required this.recordActive,
    required this.sky,
    required this.rainbow,
    required this.accent,
    required this.dreamBody,
  });

  final Color tagLucid;
  final Color tagVivid;
  final Color tagNightmare;
  final Color tagRecurring;
  final Color tagFragment;
  final Color meadow;
  final Color recordActive;

  /// Hero surfaces only: header, widgets, empty states.
  final LinearGradient sky;

  /// The mark of a lucid dream. Used for nothing else.
  final LinearGradient rainbow;

  /// Script accent line, at most one phrase per screen.
  final TextStyle accent;

  /// Reading and editing a dream.
  final TextStyle dreamBody;

  static const _rainbow = LinearGradient(colors: GradientTokens.rainbow);

  static LinearGradient _vertical(List<Color> c) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: c,
  );

  factory DreamColors.forSky(
    DreamSky sky, {
    required TextStyle accent,
    required TextStyle dreamBody,
  }) => switch (sky) {
    DreamSky.dusk => DreamColors(
      tagLucid: DuskTokens.tagLucid,
      tagVivid: DuskTokens.tagVivid,
      tagNightmare: DuskTokens.tagNightmare,
      tagRecurring: DuskTokens.tagRecurring,
      tagFragment: DuskTokens.tagFragment,
      meadow: DuskTokens.meadow,
      recordActive: DuskTokens.recordActive,
      sky: _vertical(GradientTokens.skyDusk),
      rainbow: _rainbow,
      accent: accent,
      dreamBody: dreamBody,
    ),
    DreamSky.daydream => DreamColors(
      tagLucid: DaydreamTokens.tagLucid,
      tagVivid: DaydreamTokens.tagVivid,
      tagNightmare: DaydreamTokens.tagNightmare,
      tagRecurring: DaydreamTokens.tagRecurring,
      tagFragment: DaydreamTokens.tagFragment,
      meadow: DaydreamTokens.meadow,
      recordActive: DaydreamTokens.recordActive,
      sky: _vertical(GradientTokens.skyDaydream),
      rainbow: _rainbow,
      accent: accent,
      dreamBody: dreamBody,
    ),
    DreamSky.ember => DreamColors(
      tagLucid: EmberTokens.tagLucid,
      tagVivid: EmberTokens.tagVivid,
      tagNightmare: EmberTokens.tagNightmare,
      tagRecurring: EmberTokens.tagRecurring,
      tagFragment: EmberTokens.tagFragment,
      meadow: EmberTokens.meadow,
      recordActive: EmberTokens.recordActive,
      sky: _vertical(GradientTokens.skyEmber),
      rainbow: _rainbow,
      accent: accent,
      dreamBody: dreamBody,
    ),
  };

  @override
  DreamColors copyWith({
    Color? tagLucid,
    Color? tagVivid,
    Color? tagNightmare,
    Color? tagRecurring,
    Color? tagFragment,
    Color? meadow,
    Color? recordActive,
    LinearGradient? sky,
    LinearGradient? rainbow,
    TextStyle? accent,
    TextStyle? dreamBody,
  }) => DreamColors(
    tagLucid: tagLucid ?? this.tagLucid,
    tagVivid: tagVivid ?? this.tagVivid,
    tagNightmare: tagNightmare ?? this.tagNightmare,
    tagRecurring: tagRecurring ?? this.tagRecurring,
    tagFragment: tagFragment ?? this.tagFragment,
    meadow: meadow ?? this.meadow,
    recordActive: recordActive ?? this.recordActive,
    sky: sky ?? this.sky,
    rainbow: rainbow ?? this.rainbow,
    accent: accent ?? this.accent,
    dreamBody: dreamBody ?? this.dreamBody,
  );

  @override
  DreamColors lerp(DreamColors? other, double t) {
    if (other == null) return this;
    return DreamColors(
      tagLucid: Color.lerp(tagLucid, other.tagLucid, t)!,
      tagVivid: Color.lerp(tagVivid, other.tagVivid, t)!,
      tagNightmare: Color.lerp(tagNightmare, other.tagNightmare, t)!,
      tagRecurring: Color.lerp(tagRecurring, other.tagRecurring, t)!,
      tagFragment: Color.lerp(tagFragment, other.tagFragment, t)!,
      meadow: Color.lerp(meadow, other.meadow, t)!,
      recordActive: Color.lerp(recordActive, other.recordActive, t)!,
      sky: LinearGradient.lerp(sky, other.sky, t)!,
      rainbow: rainbow,
      accent: TextStyle.lerp(accent, other.accent, t)!,
      dreamBody: TextStyle.lerp(dreamBody, other.dreamBody, t)!,
    );
  }
}

extension DreamThemeX on BuildContext {
  DreamColors get dream => Theme.of(this).extension<DreamColors>()!;
}
