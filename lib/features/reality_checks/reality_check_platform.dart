import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'reality_check_config.dart';

/// Native side: Android `realitycheck/RealityCheckChannel.kt`,
/// iOS `Runner/RealityCheckBridge.swift`.
class RealityCheckPlatform {
  RealityCheckPlatform({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('lucidtracker/reality_checks');

  final MethodChannel _channel;

  Future<RealityCheckConfig> getConfig() async {
    final map = await _call<Map<Object?, Object?>>('getConfig');
    return map == null
        ? const RealityCheckConfig()
        : RealityCheckConfig.fromMap(map);
  }

  Future<void> setConfig(RealityCheckConfig config) =>
      _call<void>('setConfig', config.toMap());

  Future<RealityCheckStatus> status() async {
    final map = await _call<Map<Object?, Object?>>('status');
    return map == null
        ? const RealityCheckStatus()
        : RealityCheckStatus.fromMap(map);
  }

  /// Android: opens Settings > Notification access for this app.
  Future<void> openListenerSettings() => _call<void>('openListenerSettings');

  /// Shows the OS notification prompt, or the app's notification settings
  /// if the user already declined.
  Future<void> requestNotifications() => _call<void>('requestNotifications');

  /// Posts a reality check right away. Returns false if notifications are off.
  Future<bool> tryNow() async => await _call<bool>('tryNow') ?? false;

  Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null; // Tests and desktop builds have no native side.
    }
  }
}

final realityCheckPlatformProvider = Provider<RealityCheckPlatform>(
  (ref) => RealityCheckPlatform(),
);
