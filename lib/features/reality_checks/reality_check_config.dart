/// Reality-check reminder settings (docs/REALITY_CHECKS.md).
///
/// The native side owns these settings (Android SharedPreferences, iOS
/// UserDefaults) so the notification listener and alarms work without
/// starting Flutter. This class mirrors them for the settings screen.
library;

import 'reality_check_catalog.dart';

/// Incoming events that can prompt a reality check (Android only).
enum RealityTrigger {
  calls('calls', 'Phone calls', 'Incoming and missed calls, any calling app'),
  sms('sms', 'SMS', 'Your default messaging app'),
  whatsapp(
    'whatsapp',
    'WhatsApp',
    'Messages from WhatsApp and WhatsApp Business',
  ),
  otherMessaging(
    'other_messaging',
    'Other messengers',
    'Telegram, Signal, Messenger, Viber, Discord, LINE, Snapchat',
  );

  const RealityTrigger(this.key, this.label, this.description);
  final String key;
  final String label;
  final String description;

  static RealityTrigger? fromKey(String key) {
    for (final t in values) {
      if (t.key == key) return t;
    }
    return null;
  }
}

class RealityCheckConfig {
  const RealityCheckConfig({
    this.enabled = false,
    this.triggers = const {},
    this.randomPerDay = 0,
    this.windowStartMinute = 10 * 60,
    this.windowEndMinute = 21 * 60,
    this.cooldownMinutes = 30,
    this.checks = RealityCheckKind.defaults,
  });

  /// Defaults applied the first time the user turns the feature on.
  static const starter = RealityCheckConfig(enabled: true, randomPerDay: 5);

  static const maxRandomPerDay = 10;
  static const cooldownChoices = [15, 30, 60, 120];

  final bool enabled;
  final Set<RealityTrigger> triggers;
  final int randomPerDay;
  final int windowStartMinute;
  final int windowEndMinute;
  final int cooldownMinutes;

  /// The checks the user practises. Reminders rotate through them.
  final Set<RealityCheckKind> checks;

  RealityCheckConfig copyWith({
    bool? enabled,
    Set<RealityTrigger>? triggers,
    int? randomPerDay,
    int? windowStartMinute,
    int? windowEndMinute,
    int? cooldownMinutes,
    Set<RealityCheckKind>? checks,
  }) => RealityCheckConfig(
    enabled: enabled ?? this.enabled,
    triggers: triggers ?? this.triggers,
    randomPerDay: randomPerDay ?? this.randomPerDay,
    windowStartMinute: windowStartMinute ?? this.windowStartMinute,
    windowEndMinute: windowEndMinute ?? this.windowEndMinute,
    cooldownMinutes: cooldownMinutes ?? this.cooldownMinutes,
    checks: checks ?? this.checks,
  );

  Map<String, Object> toMap() => {
    'enabled': enabled,
    'triggers': [for (final t in triggers) t.key],
    'randomPerDay': randomPerDay,
    'windowStartMinute': windowStartMinute,
    'windowEndMinute': windowEndMinute,
    'cooldownMinutes': cooldownMinutes,
    'checks': [for (final c in checks) c.key],
  };

  factory RealityCheckConfig.fromMap(Map<Object?, Object?> m) {
    int intOr(String key, int fallback) =>
        (m[key] as num?)?.toInt() ?? fallback;
    return RealityCheckConfig(
      enabled: m['enabled'] as bool? ?? false,
      triggers: {
        for (final k in (m['triggers'] as List?) ?? const [])
          if (k is String && RealityTrigger.fromKey(k) != null)
            RealityTrigger.fromKey(k)!,
      },
      randomPerDay: intOr('randomPerDay', 0).clamp(0, maxRandomPerDay),
      windowStartMinute: intOr('windowStartMinute', 600).clamp(0, 1439),
      windowEndMinute: intOr('windowEndMinute', 1260).clamp(0, 1439),
      cooldownMinutes: intOr('cooldownMinutes', 30),
      checks: _checksFrom(m['checks']),
    );
  }

  static Set<RealityCheckKind> _checksFrom(Object? raw) {
    final checks = {
      for (final k in (raw as List?) ?? const [])
        if (k is String && RealityCheckKind.fromKey(k) != null)
          RealityCheckKind.fromKey(k)!,
    };
    return checks.isEmpty ? RealityCheckKind.defaults : checks;
  }

  @override
  bool operator ==(Object other) =>
      other is RealityCheckConfig &&
      other.enabled == enabled &&
      other.triggers.length == triggers.length &&
      other.triggers.containsAll(triggers) &&
      other.randomPerDay == randomPerDay &&
      other.windowStartMinute == windowStartMinute &&
      other.windowEndMinute == windowEndMinute &&
      other.cooldownMinutes == cooldownMinutes &&
      other.checks.length == checks.length &&
      other.checks.containsAll(checks);

  @override
  int get hashCode => Object.hash(
    enabled,
    Object.hashAllUnordered(triggers),
    randomPerDay,
    windowStartMinute,
    windowEndMinute,
    cooldownMinutes,
    Object.hashAllUnordered(checks),
  );
}

/// What the platform can do and what the user has allowed.
class RealityCheckStatus {
  const RealityCheckStatus({
    this.triggersSupported = false,
    this.listenerAccess = false,
    this.notificationsAllowed = false,
  });

  factory RealityCheckStatus.fromMap(Map<Object?, Object?> m) =>
      RealityCheckStatus(
        triggersSupported: m['triggersSupported'] as bool? ?? false,
        listenerAccess: m['listenerAccess'] as bool? ?? false,
        notificationsAllowed: m['notificationsAllowed'] as bool? ?? false,
      );

  /// Android: reacting to calls and messages is possible on this device.
  final bool triggersSupported;

  /// Android: the user turned on Notification access for this app.
  final bool listenerAccess;

  /// The app may post notifications (needed for any reality check).
  final bool notificationsAllowed;
}
