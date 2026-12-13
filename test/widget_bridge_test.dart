import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/app/deep_links.dart';
import 'package:lucidtracker/app/launch_actions.dart';
import 'package:lucidtracker/data/db/app_database.dart';
import 'package:lucidtracker/data/repositories/dream_repository.dart';
import 'package:lucidtracker/features/widget_bridge/widget_bridge.dart';

import 'helpers/fakes.dart';

void main() {
  test('pushes streak and last capture, never dream text', () async {
    final now = DateTime(2026, 12, 14, 6, 42);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DreamRepository(db, clock: () => now);
    final host = FakeWidgetHost();
    final bridge = WidgetBridge(
      repository: repo,
      host: host,
      theme: () => 'dusk',
      clock: () => now,
    )..start();
    addTearDown(bridge.stop);

    await repo.createDream(
      body: 'A secret dream',
      dreamDate: DateTime(2026, 12, 13),
    );
    await repo.createDream(title: 'Another secret');
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final last = host.saved.last;
    expect(last['streak_current'], 2);
    expect(last['recorded_today'], true);
    expect(last['last_capture_epoch_ms'], now.millisecondsSinceEpoch);
    expect(last['last_nights'], '0000011');
    expect(last['theme'], 'dusk');
    expect(last.values.whereType<String>().join(), isNot(contains('secret')));
    expect(host.refreshes, greaterThan(0));
  });

  test('shortcut types map to capture routes', () {
    expect(
      routeForDeepLink(Uri.parse(LaunchActions.shortcuts['record']!)),
      '/capture?mode=voice&autostart=1',
    );
    expect(
      routeForDeepLink(Uri.parse(LaunchActions.shortcuts['write']!)),
      '/capture?mode=text',
    );
  });

  test('home_widget click URIs keep working with the homeWidget marker', () {
    expect(
      routeForDeepLink(Uri.parse('lucidtracker://capture/voice?homeWidget')),
      '/capture?mode=voice&autostart=1',
    );
  });
}
