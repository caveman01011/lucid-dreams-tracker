import 'package:material_ui/material_ui.dart';

import 'color_schemes.dart';
import 'dream_colors.dart';
import 'tokens.dart';
import 'typography.dart';

ThemeData buildTheme(DreamSky sky) {
  final cs = schemeFor(sky);
  final text = buildTextTheme(cs);
  final dream = DreamColors.forSky(
    sky,
    accent: styleFor(TypeScale.accent, cs.onSurface),
    dreamBody: styleFor(TypeScale.dreamBody, cs.onSurface),
  );
  final isLight = cs.brightness == Brightness.light;

  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    textTheme: text,
    fontFamily: FontFamilies.ui,
    scaffoldBackgroundColor: cs.surface,
    extensions: [dream],
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      foregroundColor: cs.onSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.headlineSmall,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: cs.surfaceContainer,
      elevation: isLight ? 1 : 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: cs.tertiary,
      foregroundColor: cs.onTertiary,
      extendedTextStyle: text.labelLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cs.surfaceContainer,
      indicatorColor: cs.secondaryContainer,
      height: 80,
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      selectedColor: cs.secondaryContainer,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surfaceContainerHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide.none,
      ),
    ),
    searchBarTheme: SearchBarThemeData(
      backgroundColor: WidgetStatePropertyAll(cs.surfaceContainerHigh),
      elevation: const WidgetStatePropertyAll(0),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cs.surfaceContainerLow,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    listTileTheme: ListTileThemeData(iconColor: cs.onSurfaceVariant),
  );
}
