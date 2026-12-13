import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Local notifications only; there is no push server (spec §4.7).
abstract class NotificationsPort {
  /// Called with a lucidtracker:// URI when a notification or one of its
  /// actions is tapped.
  Future<void> init(void Function(Uri) onOpen);

  /// Asks for notification permission (Android 13+, iOS). True if granted.
  Future<bool> requestPermission();

  Future<void> scheduleReminder(int id, DateTime at);
  Future<void> cancelReminders();

  /// The URI the app was launched from, if a notification opened it.
  Future<Uri?> launchUri();
}

class LocalNotifications implements NotificationsPort {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const reminderIds = [100, 101, 102, 103, 104, 105, 106, 107];
  static const _category = 'morning';
  static const _actions = {
    'record': 'lucidtracker://capture/voice',
    'write': 'lucidtracker://capture/text',
  };

  static Uri? _uriFor(NotificationResponse r) {
    final s = _actions[r.actionId] ?? r.payload;
    return s == null ? null : Uri.tryParse(s);
  }

  @override
  Future<void> init(void Function(Uri) onOpen) async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    final local = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(local.identifier));
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            DarwinNotificationCategory(
              _category,
              actions: [
                DarwinNotificationAction.plain(
                  'record',
                  'Record',
                  options: {DarwinNotificationActionOption.foreground},
                ),
                DarwinNotificationAction.plain(
                  'write',
                  'Write',
                  options: {DarwinNotificationActionOption.foreground},
                ),
              ],
            ),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final uri = _uriFor(r);
        if (uri != null) onOpen(uri);
      },
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    if (Platform.isIOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }
    return false;
  }

  @override
  Future<void> scheduleReminder(int id, DateTime at) => _plugin.zonedSchedule(
    id: id,
    scheduledDate: tz.TZDateTime.from(at, tz.local),
    title: 'Good morning, dreamer',
    body: 'What did you dream? Record it before it fades.',
    payload: 'lucidtracker://journal',
    // Inexact is fine for a morning nudge and needs no exact-alarm permission.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        'morning_reminder',
        'Morning reminder',
        channelDescription: 'One daily nudge to record your dreams',
        importance: Importance.defaultImportance,
        actions: [
          AndroidNotificationAction(
            'record',
            'Record',
            showsUserInterface: true,
          ),
          AndroidNotificationAction('write', 'Write', showsUserInterface: true),
        ],
      ),
      iOS: DarwinNotificationDetails(categoryIdentifier: _category),
    ),
  );

  @override
  Future<void> cancelReminders() async {
    for (final id in reminderIds) {
      await _plugin.cancel(id: id);
    }
  }

  @override
  Future<Uri?> launchUri() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    final r = details?.notificationResponse;
    if (details?.didNotificationLaunchApp != true || r == null) return null;
    return _uriFor(r);
  }
}
