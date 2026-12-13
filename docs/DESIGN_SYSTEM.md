# Design System: Soft Liminal

The visual language for the Lucid Dreams Tracker app. It maps one-to-one onto Flutter Material 3 (`ThemeData`, `ColorScheme`, `TextTheme`, component themes) plus one `ThemeExtension`.

| File | What it is |
|---|---|
| `docs/DESIGN_SYSTEM.md` | This document: rules, tokens, components, screens, widgets |
| `docs/design/tokens.json` | Machine-readable tokens, the source of truth for `lib/theme/tokens.dart` |
| `docs/design/PHILOSOPHY.md` | The aesthetic manifesto (canvas-design skill) |
| `docs/design/boards/*.png`, `docs/design/design-boards.pdf` | Six visual boards |
| `docs/design/src/*.html` | Board sources. Re-render with `node docs/design/src/render.js` |

Scope note: product rules live in `docs/SPEC.md`, architecture and packaging in `docs/TECHNICAL_BLUEPRINT.md`. This file only covers how things look and behave on screen.

---

## 1. Principles

1. **Stock Flutter first.** Every screen is built from Material 3 widgets themed through `ThemeData`. Nothing is subclassed to change its look. Custom widgets exist only where Material has no equivalent (record button, waveform, sketch pad, dream card layout, streak dots). They are composed from `Material`, `InkWell`, `CustomPainter` and theme tokens, so they still inherit ripples, focus, semantics and text scaling.
2. **The warm thing is the next thing.** Tertiary (peach) is reserved for recording. On any screen, the brightest, warmest object is the action to take right now.
3. **Written in the dark.** Dusk (dark) is the default theme because people record minutes after waking. Ember is a dimmer, red-shifted option for those first minutes. Daydream (light) follows the system light setting.
4. **Dreamcore, not neon.** Cobalt skies, pink and peach clouds, a meadow horizon, white molded plastic. Gradients and film grain appear only on hero surfaces (header sky, widgets, empty states), never behind body text.
5. **The rainbow means lucid.** The pastel rainbow gradient is the mark of a lucid dream and is used for nothing else.
6. **Sleepy thumbs.** Touch targets are at least 48 dp, the record button at least 80 dp, and the main flows work one-handed.

Moodboard: the three reference images the owner shared (rainbow over white chairs, a road ending at a sea of clouds, chairs on a hill at violet dusk). Colours were sampled from them with a median-cut quantizer and then tuned for contrast. The reference images themselves are not committed.

---

## 2. Colour

### 2.1 Reference palette (from the moodboard)

| Name | Hex | Where it came from |
|---|---|---|
| Cobalt sky | `#1E4FA8` | noon sky, pictures 1 and 2 |
| Cerulean | `#1591CE` | lower sky, picture 1 |
| Cloud pink | `#FCD9DF` | cumulus, picture 1 |
| Rose cloud | `#E7A0AB` | dusk clouds, picture 3 |
| Peach cloud | `#F7B38F` | sunlit cloud edges, picture 3 |
| Dusk violet | `#6F69B1` | evening sky, picture 3 |
| Lilac | `#997EBA` | horizon haze, picture 3 |
| Meadow | `#6E8A3A` | grass, all three |
| Mountain haze | `#9191A3` | distant ridges, picture 1 |
| Plastic white | `#F2EAF5` | the chairs |

### 2.2 Schemes: three skies

Each scheme is a complete `ColorScheme`. Every `on*` / base pair was checked at 4.5:1 or better (WCAG AA for body text).

| Role | Dusk (dark, default) | Daydream (light) | Ember (dark, dim) |
|---|---|---|---|
| `primary` | `#C4B2F0` | `#2A55B0` | `#E89A7C` |
| `onPrimary` | `#2A1A5E` | `#FFFFFF` | `#3A120A` |
| `primaryContainer` | `#4A3C8A` | `#D9E3FF` | `#4F2219` |
| `onPrimaryContainer` | `#EAE0FF` | `#001A43` | `#FFD3C3` |
| `secondary` | `#F6C1CF` | `#A4456A` | `#C9937E` |
| `onSecondary` | `#4A1A2C` | `#FFFFFF` | `#33170D` |
| `secondaryContainer` | `#6A3247` | `#FFD9E2` | `#47271C` |
| `onSecondaryContainer` | `#FFD9E2` | `#3E0021` | `#F5CDBD` |
| `tertiary` (record) | `#F7B38F` | `#9A4A22` | `#F0A060` |
| `onTertiary` | `#4A2210` | `#FFFFFF` | `#3A1A00` |
| `tertiaryContainer` | `#6E3A22` | `#FFDCCB` | `#55300F` |
| `onTertiaryContainer` | `#FFDCCB` | `#351000` | `#FFD7B5` |
| `error` | `#FFB4AB` | `#BA1A1A` | `#FF9B8A` |
| `onError` | `#690005` | `#FFFFFF` | `#4A0A02` |
| `surface` | `#15122B` | `#F8F5FA` | `#0C0605` |
| `onSurface` | `#F2EAF5` | `#1A1B2E` | `#E8B7A4` |
| `onSurfaceVariant` | `#B9B0D4` | `#4A4A63` | `#B48475` |
| `surfaceContainerLowest` | `#0E0C1F` | `#FFFFFF` | `#080403` |
| `surfaceContainerLow` | `#1A1733` | `#F2EEF6` | `#140A08` |
| `surfaceContainer` | `#211D3E` | `#ECE8F2` | `#1B0E0B` |
| `surfaceContainerHigh` | `#2A2550` | `#E6E1EE` | `#241310` |
| `surfaceContainerHighest` | `#342E5E` | `#DFD9E9` | `#2E1814` |
| `outline` | `#7A72A6` | `#78789A` | `#6B463C` |
| `outlineVariant` | `#3D3766` | `#C9C6DA` | `#3A2420` |
| `inverseSurface` | `#F2EAF5` | `#2F3045` | `#E8B7A4` |
| `inversePrimary` | `#5B4BA8` | `#B0C6FF` | `#8A3E28` |

The full list, including container `on*` colours, is in `docs/design/tokens.json`.

**Theme selection.** Settings offers *System* (Daydream in light, Dusk in dark), *Always Dusk* and *Always Daydream*. A separate switch, *Ember mode at wake-up*, applies Ember during a time window (default 05:00 to 08:00) on the record and morning-entry routes. Dynamic colour (Material You) is off: the palette is the brand.

### 2.3 `ThemeExtension<DreamColors>`

Everything not covered by `ColorScheme` lives in one extension, so widgets read `Theme.of(context).extension<DreamColors>()!`.

| Field | Dusk | Daydream | Ember | Use |
|---|---|---|---|---|
| `tagLucid` | `#C4B2F0` | `#5B4BA8` | `#E89A7C` | lucid tag text and dot (chip fill uses `rainbow`) |
| `tagVivid` | `#F7B38F` | `#9A4A22` | `#F0A060` | vivid tag |
| `tagNightmare` | `#E8899A` | `#A3324A` | `#D9776B` | nightmare tag |
| `tagRecurring` | `#8EC1EE` | `#2A5CA8` | `#C9937E` | recurring tag |
| `tagFragment` | `#A7A3BE` | `#5F5B78` | `#A8786A` | fragment tag |
| `meadow` | `#A6C77A` | `#4F6E22` | `#C9A27E` | streak dots, saved state |
| `recordActive` | `#FFA07A` | `#B4531F` | `#FF8F5E` | record button while recording |
| `sky` | gradient | gradient | gradient | header, widgets, empty states |
| `rainbow` | gradient | gradient | gradient | lucid only |

Gradients:

```
skyDusk     #3B3778 → #6F69B1 → #B086B8 → #E7A0AB → #F7B38F   (top → bottom)
skyDaydream #1E4FA8 → #3C86D0 → #9FC6EC
skyEmber    #0C0605 → #2E1814 → #4F2219
rainbow     #F4A7B0 #F7C59A #F3E39B #B5DCA0 #9CC7EA #B8A6E6   (left → right)
```

Tag colours pass 4.5:1 as text on `surfaceContainer` in every scheme. Tag chips use the colour at 16% alpha as the fill and the full colour as the label.

### 2.4 Film grain

Hero surfaces carry a 4% monochrome noise overlay (a tiled 256 px PNG in `assets/textures/grain.png`, `BlendMode.overlay`). It is never applied to lists, text fields or dialogs, and it is disabled when `MediaQuery.highContrast` is true.

---

## 3. Typography

The owner supplied two font packs. Both are licensed by 1001fonts as **free for personal use only**: no commercial use, no redistribution. So the system runs on two tiers:

| Role | Design font (owner's pack) | Release font (OFL, Google Fonts) | Used for |
|---|---|---|---|
| Display | **Lucid Dream** | **Bagel Fat One** | wordmark, hero numbers ("84 nights"), empty states, widget titles |
| Headline | **Forever Dreaming** | **Fredoka** 400 | headlines, dream titles, section titles |
| UI / body | Fredoka | Fredoka 400 / 600 | every control, body text, the dream text itself |
| Accent | **Forever Dreaming Script** | **Sacramento** | one handwritten phrase per screen at most ("good morning, dreamer") |
| Data | DM Mono | DM Mono | timestamps, durations, counts, labels, the VHS-style date stamp |

The release fonts were picked by rendering them side by side with the originals: Bagel Fat One has the same wobbly 70s bubble shapes as Lucid Dream, Fredoka shares Forever Dreaming's rounded geometric skeleton, and Sacramento is a monoline casual script like Forever Dreaming Script.

**Licensing rule.** The personal-use fonts are never committed. They live in `assets/fonts/private/` and `docs/design/src/fonts/private/`, which are both in `.gitignore`. The app resolves the family at build time: if the private files are present (owner's personal build) it uses them, otherwise it falls back to the OFL fonts. Any build that is distributed publicly, including a free store listing, must use the OFL fonts unless a commercial licence is bought from the font authors.

### 3.1 Type scale (`TextTheme`)

| Role | Family | Size / line height | Weight | Tracking |
|---|---|---|---|---|
| `displayLarge` | display | 56 / 60 | 400 | 0.5 |
| `displayMedium` | display | 44 / 48 | 400 | 0.5 |
| `displaySmall` | display | 36 / 40 | 400 | 0.25 |
| `headlineLarge` | headline | 32 / 38 | 400 | 0 |
| `headlineMedium` | headline | 28 / 34 | 400 | 0 |
| `headlineSmall` | headline | 24 / 30 | 400 | 0 |
| `titleLarge` | ui | 20 / 28 | 600 | 0 |
| `titleMedium` | ui | 16 / 24 | 600 | 0.1 |
| `titleSmall` | ui | 14 / 20 | 600 | 0.1 |
| `bodyLarge` | ui | 16 / 24 | 400 | 0.15 |
| `bodyMedium` | ui | 14 / 20 | 400 | 0.2 |
| `bodySmall` | ui | 12 / 16 | 400 | 0.3 |
| `labelLarge` | ui | 14 / 20 | 600 | 0.1 |
| `labelMedium` | mono | 12 / 16 | 400 | 0.8 |
| `labelSmall` | mono | 11 / 16 | 400 | 1.2 |

Two extra styles live in `DreamTypography` (part of the same `ThemeExtension`): `accent` (script, 34 / 40) and `dreamBody` (ui, 18 / 28) for reading and editing a dream.

Rules: never set display or accent below 24 sp; the display face is for two to four words, never sentences. All text respects `MediaQuery.textScaler`; layouts are tested at 200%.

---

## 4. Space, shape, elevation, motion

| Token | Values (dp) |
|---|---|
| Spacing (4 pt grid) | `xxs 2 · xs 4 · sm 8 · md 12 · lg 16 · xl 24 · xxl 32 · xxxl 48 · huge 64` |
| Radius | `xs 4 · sm 8 · md 12 · lg 20 · xl 28 · full` |
| Sizes | min touch 48 · record 88 (compact 64, hero 112) · FAB 56 · app bar 64 · nav bar 80 · sketch thumb 64–72 |

- Screen horizontal padding: 16. Card padding: 16. Gap between cards: 10 to 12.
- **Shape** is "molded plastic": cards `lg` 20, sheets and dialogs `xl` 28, chips `sm` 8, buttons `full`.
- **Elevation.** Dusk and Ember use tonal elevation only (surface container steps), no shadows. Daydream may use M3 levels 1 to 2. The record button is the only element with a coloured glow.
- **Motion.** Durations: instant 80, short 160, medium 280, long 480, breath 2400 (the record halo loop). Curves: `Easing.standard` for most, `Easing.emphasizedDecelerate` for entering routes and sheets. When `MediaQuery.disableAnimations` is true, the halo stops pulsing and shows a static ring.

---

## 5. Flutter mapping

### 5.1 File layout (proposal for the technical blueprint)

```
lib/theme/
  tokens.dart          // generated from docs/design/tokens.json (consts only)
  color_schemes.dart   // duskScheme, daydreamScheme, emberScheme
  typography.dart      // buildTextTheme(), font family resolution
  dream_colors.dart    // ThemeExtension<DreamColors> incl. gradients + DreamTypography
  app_theme.dart       // buildTheme(ColorScheme) -> ThemeData with all component themes
```

### 5.2 Skeleton

```dart
ThemeData buildTheme(ColorScheme cs, DreamColors dream) {
  final text = buildTextTheme(cs);
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    textTheme: text,
    scaffoldBackgroundColor: cs.surface,
    extensions: [dream],
    splashFactory: InkSparkle.splashFactory, // Android; falls back to InkRipple elsewhere
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,

    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.headlineSmall,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: cs.surfaceContainer,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: cs.tertiary,          // the Record FAB is the warm object
      foregroundColor: cs.onTertiary,
      extendedTextStyle: text.labelLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cs.surfaceContainer,
      indicatorColor: cs.secondaryContainer,
      height: 80,
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      selectedColor: cs.secondaryContainer,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surfaceContainerHigh,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cs.surfaceContainerLow,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating),
    sliderTheme: SliderThemeData(year2023: false), // 2024 M3 slider look
    progressIndicatorTheme: ProgressIndicatorThemeData(year2023: false),
  );
}
```

`CardThemeData`, `DialogThemeData` and the `year2023` flags reflect the current Flutter stable API; check them against the SDK version the technical blueprint pins.

### 5.3 Fonts in Flutter

- Use `google_fonts` for Fredoka, Bagel Fat One, Sacramento and DM Mono, but bundle the font files under `assets/google_fonts/` and set `GoogleFonts.config.allowRuntimeFetching = false`, so the app works offline from first launch.
- Private fonts are declared in a separate `pubspec` font block that only exists in the owner's local build (or loaded with `FontLoader` from `assets/fonts/private/` if present). `typography.dart` checks a compile-time flag `--dart-define=PRIVATE_FONTS=true` and picks the family names accordingly.

---

## 6. Components

### 6.1 Stock Material 3 (themed only, no subclasses)

| Need | Widget | Notes |
|---|---|---|
| App frame | `Scaffold`, `NavigationBar` (3 destinations) | Journal · Calendar · Recall |
| Home header | `CustomScrollView` + `SliverAppBar.large` | `flexibleSpace` paints the sky gradient + grain |
| Record entry point | `FloatingActionButton.extended` | tertiary, icon `Icons.mic_rounded`, label "Record" |
| Primary / secondary actions | `FilledButton`, `FilledButton.tonal`, `OutlinedButton`, `TextButton` | "Save dream" filled; "Add sketch" tonal |
| Entry mode | `SegmentedButton<EntryMode>` | Voice · Text · Sketch |
| Tags | `FilterChip` (filter), `InputChip` (edit) | dot avatar uses `DreamColors.tag*` |
| Search | `SearchAnchor` + `SearchBar` | searches title, text, tags |
| Clarity | `Slider` (0 to 5, 10 divisions) | shown read-only as moon phases |
| Dates | `showDatePicker`, `CalendarDatePicker` | Calendar tab |
| Settings | `ListTile`, `SwitchListTile`, `RadioListTile` | theme, Ember window, reminders |
| Import steps | `LinearProgressIndicator`, `DropdownMenu`, `CheckboxListTile` | see §7.4 |
| Feedback | `SnackBar` (floating, with Undo), `AlertDialog` for destructive actions | delete asks; save never asks |
| Sheets | `showModalBottomSheet` | sketch pad, tag editor, share |
| Icons | `Icons.*_rounded` (Material Symbols Rounded) | matches the molded look |

### 6.2 Custom widgets (the only five)

**RecordButton**
- Sizes: 88 default, 64 compact, 112 hero (record route, Ember).
- Fill: radial gradient from a light centre to `tertiary` (`recordActive` while recording), inner top highlight 2 dp white at 55%, coloured glow `tertiary` at 55% alpha, blur 40, offset y 18.
- States: *idle* (mic) → *recording* (stop icon, two concentric halo rings at 18% and 36% that breathe on a 2400 ms loop) → *saved* (meadow fill + check for 600 ms, then back to idle) → *disabled* (38% opacity, no glow). Tap toggles; long-press records while held.
- Built from `Material(shape: CircleBorder())` + `InkWell` + `DecoratedBox`. Semantics label switches between "Start recording" and "Stop and save recording". Haptic `HapticFeedback.mediumImpact()` on start and stop.

**DreamCard**
- `Card` (filled, `surfaceContainer`) with an `InkWell`. Layout: VHS-style date stamp (`labelMedium`, `tertiary`, soft glow) and clarity moons on the first row; title in `headlineSmall` (max 2 lines); excerpt in `bodyMedium` / `onSurfaceVariant` (max 2 lines); footer with tag chips and attachment meta (voice duration, sketch count).
- Hero animation on the title into the detail screen.

**VoiceNotePlayer**
- Pill on `surfaceContainerHigh`: 40 dp tertiary play button, waveform (`CustomPainter`, 2.5 dp bars, played portion in `tertiary`), duration in mono. Drag on the waveform to seek.

**SketchPad and SketchStrip**
- Pad: full-height modal sheet, white canvas in every theme (sketches stay legible when exported), pen colours drawn from the reference palette, undo / redo / clear in a stock `BottomAppBar`. Saved as PNG.
- Strip: horizontal list of 64 to 72 dp rounded thumbnails plus an outlined "add" tile.

**RecallStreak and ClarityMoons**
- Streak: a row of 9 to 14 dp dots, `meadow` for a recalled night, rainbow conic fill for a lucid night, 22% `onSurface` for a missed night.
- Moons: five 12 to 18 dp circles, full, half or empty, `primary` fill. Read-only display of the `Slider` value.

---

## 7. Screens

Boards: `docs/design/boards/05-screens.png`.

### 7.1 Journal (home)
`SliverAppBar.large` with the sky gradient: accent line ("good morning, dreamer", changes with time of day), display number ("84 nights"), a mono summary line, and the streak dots. Below: `SearchBar`, then `SliverList` of DreamCards grouped by Today / This week / month headers (`labelMedium`). Extended FAB "Record" bottom-right. Empty state: sky illustration with the line "Your first dream goes here" and a large RecordButton.

### 7.2 Record
Full-screen route, reachable from the FAB, the widget and a deep link. VHS timestamp top-right ("● REC AM 05:42:07"), accent prompt, a large mono-display timer, a live waveform, and the 112 dp RecordButton centred low for thumb reach. Text buttons: Pause, Add text. Closing the route saves automatically; a SnackBar offers Undo.

### 7.3 Dream detail / edit
Edit in place, no separate edit mode. Date stamp, headline title (editable `TextField` styled as `headlineMedium`, no underline until focus), VoiceNotePlayer, dream text in `dreamBody`, tags (`FilterChip` + "Tag" `ActionChip`), clarity moons (tap opens the `Slider` in a sheet), SketchStrip.

### 7.4 JSON import
Three steps with a `LinearProgressIndicator`: (1) pick file (`file_picker`, `.json` only), (2) map fields with three `DropdownMenu`s (title, text, date) pre-filled from known formats such as Google Keep Takeout, (3) preview with `CheckboxListTile`s; entries that do not look like dreams are unchecked and marked "skipped". The primary button states the count: "Import 42 dreams". Finish with a summary and a "View journal" button.

### 7.5 Wake-up (Ember)
Optional morning entry shown when the app opens inside the Ember window. Almost black, red-shifted, one script line ("you're awake."), one question, a 120 dp RecordButton, and tonal Write / Sketch buttons. No navigation bar.

---

## 8. Home-screen widgets

Boards: `docs/design/boards/06-widgets.png`.

| Size | Android cells | iOS family | Content |
|---|---|---|---|
| Small | 2×2 (~170×170 dp) | `systemSmall` | Sky background, 80+ dp record orb, label "RECORD DREAM". One tap starts recording. |
| Medium | 4×2 (~360×170 dp) | `systemMedium` | Record orb left; right: streak count in display font, last-7-nights dots, three actions Write · Sketch · Journal. |
| Large | 4×4 (~360×380 dp) | `systemLarge` | Sky header with "last night" + last dream title, tag + clarity, streak, then record orb and the three actions. |

- Deep links: `dreams://record`, `dreams://write`, `dreams://sketch`, `dreams://journal`, `dreams://dream/{id}`.
- Widgets are native (Jetpack Glance on Android, SwiftUI WidgetKit on iOS), fed by the `home_widget` package; colours and radii are copied from `tokens.json`, the display font is bundled in each native target (release font only).
- The widget follows the theme chosen in the app (Dusk default). Ember applies inside its time window if the user enabled it. No dynamic colour.
- All targets are at least 48 dp; the record orb is at least 80 dp. No text input on widgets.

---

## 9. Accessibility checklist

- Every `on*` pair is 4.5:1 or better in all three schemes; tag colours pass as text on cards.
- Text scales to 200% without clipping; cards grow, they never truncate titles to one line.
- Every custom widget sets `Semantics` (label, button role, value for clarity and streak).
- Colour is never the only signal: tags have text, lucid has a ✦ glyph as well as the rainbow, the recording state changes the icon as well as the colour.
- Respect `disableAnimations`, `highContrast` (drop grain and gradients behind text) and `boldText`.
- Haptics on record start and stop; audible cue optional (off by default at night).

---

## 10. Boards

| # | Board | Shows |
|---|---|---|
| 01 | `01-cover.png` | The Soft Liminal mood, the reference palette |
| 02 | `02-color.png` | Dusk, Daydream and Ember role grids, surface ramps, tags, gradients |
| 03 | `03-type.png` | Font roles, type scale, spacing, radius, moons, motion |
| 04 | `04-components.png` | Stock M3 widgets themed, and the custom widgets |
| 05 | `05-screens.png` | Journal, Record, Dream detail, JSON import, Wake-up (Ember) |
| 06 | `06-widgets.png` | Home-screen widgets in all sizes and schemes |

All six are also bundled in `docs/design/design-boards.pdf`. The boards were rendered with the owner's private fonts; without them the sources fall back to the OFL fonts automatically.
