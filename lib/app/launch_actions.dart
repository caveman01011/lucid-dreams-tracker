import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import 'package:quick_actions/quick_actions.dart';

import 'deep_links.dart';

/// Routes taps on the home-screen widget and app-icon shortcuts
/// (blueprint §7.2, §7.5). Capture routes are pushed over the journal so
/// Back returns there.
class LaunchActions {
  LaunchActions(this.router);
  final GoRouter router;
  StreamSubscription<Uri?>? _widgetClicks;

  static const shortcuts = {
    'record': 'lucidtracker://capture/voice',
    'write': 'lucidtracker://capture/text',
  };

  Future<void> start() async {
    try {
      final initial = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (initial != null) open(initial);
      _widgetClicks = HomeWidget.widgetClicked.listen((uri) {
        if (uri != null) open(uri);
      });
    } catch (_) {
      // Widgets unsupported on this platform.
    }
    try {
      const actions = QuickActions();
      await actions.initialize((type) {
        final uri = shortcuts[type];
        if (uri != null) open(Uri.parse(uri));
      });
      await actions.setShortcutItems(const [
        ShortcutItem(type: 'record', localizedTitle: 'Record dream'),
        ShortcutItem(type: 'write', localizedTitle: 'Write dream'),
      ]);
    } catch (_) {
      // Shortcuts unsupported on this platform.
    }
  }

  void open(Uri uri) {
    final route = routeForDeepLink(uri);
    if (route == null) return;
    if (route.startsWith('/capture') || route.startsWith('/dream/')) {
      router.go('/journal');
      router.push(route);
    } else {
      router.go(route);
    }
  }

  Future<void> dispose() async => _widgetClicks?.cancel();
}
