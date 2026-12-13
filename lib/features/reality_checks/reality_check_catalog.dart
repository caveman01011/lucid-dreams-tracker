/// The reality checks a user can practise (docs/REALITY_CHECKS.md §1.1).
///
/// The keys and "how" texts are mirrored in the native notifiers
/// (Android `RealityCheckNotifier.kt`, iOS `AppDelegate.swift`), which pick
/// one of the user's checks for each reminder.
library;

import 'package:material_ui/material_ui.dart';

enum RealityCheckKind {
  hands(
    'hands',
    'Look at your hands',
    'Palms up. Count your fingers and expect them to look wrong.',
    Icons.back_hand_outlined,
  ),
  nose(
    'nose',
    'Nose plug',
    'Pinch your nose shut and try to breathe. Expect the air to come through.',
    Icons.air,
  ),
  palm(
    'palm',
    'Finger through palm',
    'Gently push a finger into your other palm. Expect it to go through.',
    Icons.touch_app_outlined,
  ),
  gravity(
    'gravity',
    'Float',
    'Think "if this is a dream, I can float", push off gently and expect '
        'to rise.',
    Icons.flight_takeoff,
  ),
  change(
    'change',
    'Change something',
    'Look at something and expect it to change colour or shape when you '
        'will it.',
    Icons.auto_fix_high_outlined,
  ),
  lightSwitch(
    'switch',
    'Light switch',
    'Flip a light switch. Expect the light not to change.',
    Icons.lightbulb_outline,
    reliable: false,
  ),
  reading(
    'reading',
    'Read twice',
    'Read some text, look away, read it again. Expect it to have changed.',
    Icons.menu_book_outlined,
    reliable: false,
  );

  const RealityCheckKind(
    this.key,
    this.label,
    this.how,
    this.icon, {
    this.reliable = true,
  });

  final String key;
  final String label;
  final String how;
  final IconData icon;

  /// Works in most dreams. Switches and text sometimes behave normally in
  /// dreams, so they are marked less reliable.
  final bool reliable;

  /// Practising 2–3 different checks is recommended, so one that needs an
  /// object (a switch, text) isn't the only one.
  static const defaults = {hands, nose, palm};

  static RealityCheckKind? fromKey(String key) {
    for (final k in values) {
      if (k.key == key) return k;
    }
    return null;
  }
}

/// The mantra said after the checks. Never "I'm awake": that habit would
/// carry into dreams too.
const realityCheckMantra = "Next time I'm dreaming, I realize I'm dreaming.";
