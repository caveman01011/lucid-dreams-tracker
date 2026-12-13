import 'dart:async';
import 'dart:io';

import 'package:home_widget/home_widget.dart';

import '../../core/utils/streak.dart';
import '../../data/repositories/dream_repository.dart';
import '../../models/enums.dart';

/// Where the widget reads its data. Swappable for tests.
abstract class WidgetHost {
  Future<void> save(Map<String, Object?> data);
  Future<void> refresh();
}

class HomeWidgetHost implements WidgetHost {
  /// iOS App Group shared by Runner and the DreamWidget extension.
  static const appGroupId = 'group.com.caveman01011.lucidtracker.widget';
  static const androidName = 'DreamWidgetProvider';
  static const iOSName = 'DreamWidget';

  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;
    if (Platform.isIOS) await HomeWidget.setAppGroupId(appGroupId);
    _ready = true;
  }

  @override
  Future<void> save(Map<String, Object?> data) async {
    await _init();
    for (final e in data.entries) {
      await HomeWidget.saveWidgetData<Object>(e.key, e.value);
    }
  }

  @override
  Future<void> refresh() =>
      HomeWidget.updateWidget(androidName: androidName, iOSName: iOSName);
}

/// Pushes counts and times (never dream text, spec §4.6) to the home-screen
/// widget whenever the journal changes (blueprint §7.1).
class WidgetBridge {
  WidgetBridge({
    required this.repository,
    required this.host,
    required this.theme,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final DreamRepository repository;
  final WidgetHost host;

  /// `dusk`, `daydream` or `ember`.
  final String Function() theme;
  final DateTime Function() _now;
  StreamSubscription<void>? _sub;

  static Map<String, Object?> payload({
    required StreakInfo streak,
    required DateTime? lastCapture,
    required String theme,
  }) => {
    'streak_current': streak.current,
    'last_capture_epoch_ms': lastCapture?.millisecondsSinceEpoch ?? 0,
    'recorded_today': streak.recordedToday,
    'last_nights': streak.lastNights.map((b) => b ? '1' : '0').join(),
    'theme': theme,
  };

  void start() {
    _sub ??= repository.watchNights().listen((nights) async {
      final now = _now();
      final streak = computeStreak(
        nights.map((n) => (dreamDate: n.dreamDate, source: n.source)),
        now,
      );
      DateTime? last;
      for (final n in nights) {
        if (n.source != DreamSource.app) continue;
        if (last == null || n.createdAt.isAfter(last)) last = n.createdAt;
      }
      try {
        await host.save(
          payload(streak: streak, lastCapture: last, theme: theme()),
        );
        await host.refresh();
      } catch (_) {
        // No widget support on this platform (tests, desktop).
      }
    });
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
