import 'dart:async';

import '../../core/utils/dates.dart';
import '../../data/repositories/dream_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../models/enums.dart';
import 'notifications.dart';
import 'reminder_schedule.dart';

/// Keeps the morning reminders in sync with the settings and the journal.
class ReminderService {
  ReminderService({
    required this.notifications,
    required this.settings,
    required this.repository,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final NotificationsPort notifications;
  final SettingsRepository settings;
  final DreamRepository repository;
  final DateTime Function() _now;
  StreamSubscription<void>? _sub;
  bool? _lastRecordedToday;

  /// Reschedules now and again whenever "recorded today" changes.
  void start() {
    _sub ??= repository.watchNights().listen((nights) {
      final today = dateOnly(_now());
      // Imported dreams never affect reminders (spec §4.4.3).
      final recorded = nights.any(
        (n) => n.source == DreamSource.app && n.dreamDate == today,
      );
      if (recorded != _lastRecordedToday) {
        _lastRecordedToday = recorded;
        reschedule();
      }
    });
  }

  Future<void> stop() async => _sub?.cancel();

  Future<bool> get enabled async =>
      await settings.read(SettingsKeys.reminderEnabled) == 'true';

  Future<(int, int)> get time async =>
      parseTimeOfDay(await settings.read(SettingsKeys.reminderTime));

  Future<void> configure({
    required bool enabled,
    int? hour,
    int? minute,
  }) async {
    await settings.write(SettingsKeys.reminderEnabled, '$enabled');
    if (hour != null && minute != null) {
      await settings.write(
        SettingsKeys.reminderTime,
        formatTimeOfDay(hour, minute),
      );
    }
    await reschedule();
  }

  Future<void> reschedule() async {
    try {
      await notifications.cancelReminders();
      if (!await enabled) return;
      final (h, m) = await time;
      final times = reminderTimes(
        hour: h,
        minute: m,
        now: _now(),
        recordedToday: _lastRecordedToday ?? false,
      );
      for (final (i, t) in times.indexed) {
        await notifications.scheduleReminder(
          LocalNotifications.reminderIds[i],
          t,
        );
      }
    } catch (_) {
      // Notifications unavailable (tests, permissions revoked).
    }
  }
}
