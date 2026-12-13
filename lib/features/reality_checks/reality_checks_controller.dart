import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'reality_check_catalog.dart';
import 'reality_check_config.dart';
import 'reality_check_platform.dart';

class RealityChecksState {
  const RealityChecksState({
    this.config = const RealityCheckConfig(),
    this.status = const RealityCheckStatus(),
    this.loaded = false,
  });

  final RealityCheckConfig config;
  final RealityCheckStatus status;
  final bool loaded;

  /// Triggers are chosen but Android's Notification access is off.
  bool get needsListenerAccess =>
      config.enabled &&
      config.triggers.isNotEmpty &&
      status.triggersSupported &&
      !status.listenerAccess;

  bool get needsNotifications => config.enabled && !status.notificationsAllowed;
}

final realityChecksProvider =
    NotifierProvider<RealityChecksController, RealityChecksState>(
      RealityChecksController.new,
    );

class RealityChecksController extends Notifier<RealityChecksState> {
  RealityCheckPlatform get _platform => ref.read(realityCheckPlatformProvider);

  @override
  RealityChecksState build() {
    _load();
    return const RealityChecksState();
  }

  Future<void> _load() async {
    final config = await _platform.getConfig();
    final status = await _platform.status();
    if (!ref.mounted) return;
    state = RealityChecksState(config: config, status: status, loaded: true);
  }

  /// Re-reads permissions, e.g. when the user comes back from Settings.
  Future<void> refreshStatus() async {
    final status = await _platform.status();
    if (!ref.mounted) return;
    state = RealityChecksState(
      config: state.config,
      status: status,
      loaded: true,
    );
  }

  Future<void> update(RealityCheckConfig config) async {
    state = RealityChecksState(
      config: config,
      status: state.status,
      loaded: true,
    );
    await _platform.setConfig(config);
  }

  /// Turns the feature on or off. The first time, starts with five random
  /// reminders a day so it does something useful right away.
  Future<void> setEnabled(bool on) async {
    final current = state.config;
    final untouched = current.randomPerDay == 0 && current.triggers.isEmpty;
    await update(
      on && untouched
          ? RealityCheckConfig.starter.copyWith(
              windowStartMinute: current.windowStartMinute,
              windowEndMinute: current.windowEndMinute,
              cooldownMinutes: current.cooldownMinutes,
            )
          : current.copyWith(enabled: on),
    );
    if (on && !state.status.notificationsAllowed) {
      await _platform.requestNotifications();
    }
  }

  Future<void> setTrigger(RealityTrigger trigger, bool on) => update(
    state.config.copyWith(
      triggers: on
          ? {...state.config.triggers, trigger}
          : ({...state.config.triggers}..remove(trigger)),
    ),
  );

  /// Keeps at least one check selected.
  Future<void> setCheck(RealityCheckKind kind, bool on) {
    final next = on
        ? {...state.config.checks, kind}
        : ({...state.config.checks}..remove(kind));
    if (next.isEmpty) return Future.value();
    return update(state.config.copyWith(checks: next));
  }

  Future<void> openListenerSettings() => _platform.openListenerSettings();

  Future<void> requestNotifications() => _platform.requestNotifications();

  Future<bool> tryNow() => _platform.tryNow();
}
