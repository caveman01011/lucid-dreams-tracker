import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/app/app.dart';
import 'package:lucidtracker/app/providers.dart';
import 'package:lucidtracker/core/utils/formatting.dart';
import 'package:lucidtracker/data/repositories/settings_repository.dart';
import 'package:lucidtracker/features/journal/widgets/backup_nudge.dart';
import 'package:lucidtracker/features/settings/preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'helpers/fakes.dart';
import 'helpers/test_app.dart';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(DreamApp)));

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.text('Settings').last);
  await tester.pumpAndSettle();
}

void main() {
  group('pure helpers', () {
    test('backup nudge rules', () {
      final now = DateTime(2026, 12, 13);
      expect(
        shouldNudgeBackup(
          dreams: 30,
          lastExport: null,
          dismissedAt: null,
          now: now,
        ),
        isTrue,
      );
      expect(
        shouldNudgeBackup(
          dreams: 29,
          lastExport: null,
          dismissedAt: null,
          now: now,
        ),
        isFalse,
      );
      expect(
        shouldNudgeBackup(
          dreams: 40,
          lastExport: now,
          dismissedAt: null,
          now: now,
        ),
        isFalse,
      );
      expect(
        shouldNudgeBackup(
          dreams: 40,
          lastExport: null,
          dismissedAt: now.subtract(const Duration(days: 10)),
          now: now,
        ),
        isFalse,
      );
      expect(
        shouldNudgeBackup(
          dreams: 40,
          lastExport: null,
          dismissedAt: now.subtract(const Duration(days: 31)),
          now: now,
        ),
        isTrue,
      );
    });

    test('ember window is 05:00 to 08:00', () {
      expect(isEmberWindow(DateTime(2026, 1, 1, 4, 59)), isFalse);
      expect(isEmberWindow(DateTime(2026, 1, 1, 5)), isTrue);
      expect(isEmberWindow(DateTime(2026, 1, 1, 7, 59)), isTrue);
      expect(isEmberWindow(DateTime(2026, 1, 1, 8)), isFalse);
    });

    test('formatBytes', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(2048), '2 KB');
      expect(formatBytes(3 * 1024 * 1024 + 400 * 1024), '3.4 MB');
    });

    test('start screen parsing defaults to journal', () {
      expect(StartScreen.parse(null), StartScreen.journal);
      expect(StartScreen.parse('record'), StartScreen.record);
    });
  });

  testWidgets('turning on the reminder schedules 7 mornings', (tester) async {
    final notifications = FakeNotifications();
    final db = await pumpTestApp(
      tester,
      now: DateTime(2026, 12, 13, 6),
      notifications: notifications,
    );
    await _openSettings(tester);
    await tester.tap(find.text('Remind me to record'));
    await tester.pumpAndSettle();
    expect(notifications.scheduled, hasLength(7));
    expect(
      await SettingsRepository(db).read(SettingsKeys.reminderEnabled),
      'true',
    );

    await tester.tap(find.text('Remind me to record'));
    await tester.pumpAndSettle();
    expect(notifications.scheduled, isEmpty);
    await disposeTestApp(tester, db);
  });

  testWidgets('a denied permission leaves the reminder off', (tester) async {
    final notifications = FakeNotifications()..grant = false;
    final db = await pumpTestApp(tester, notifications: notifications);
    await _openSettings(tester);
    await tester.tap(find.text('Remind me to record'));
    await tester.pumpAndSettle();
    expect(notifications.scheduled, isEmpty);
    expect(find.textContaining('Notifications are off'), findsOneWidget);
    expect(
      await SettingsRepository(db).read(SettingsKeys.reminderEnabled),
      isNull,
    );
    await disposeTestApp(tester, db);
  });

  testWidgets('"Open the app on" is saved', (tester) async {
    final db = await pumpTestApp(tester);
    await _openSettings(tester);
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();
    expect(
      await SettingsRepository(db).read(SettingsKeys.startScreen),
      'record',
    );
    await disposeTestApp(tester, db);
  });

  testWidgets('delete all data needs DELETE and wipes dreams and media', (
    tester,
  ) async {
    final db = await pumpTestApp(tester);
    final container = _container(tester);
    final repo = container.read(dreamRepositoryProvider);
    final media = container.read(mediaPathsProvider);
    await tester.runAsync(() async {
      await repo.createDream(body: 'Flying over the sea');
      final f = File(p.join(media.root.path, 'recordings', 'x.m4a'));
      await f.create(recursive: true);
      await f.writeAsBytes(List.filled(100, 1));
    });
    await _openSettings(tester);

    await tester.scrollUntilVisible(find.text('Delete all data'), 200);
    await tester.tap(find.text('Delete all data'));
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, 'Delete everything');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'delete');
    await tester.pump();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'DELETE');
    await tester.pump();
    await tester.tap(confirm);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.text('All dreams were deleted'), findsOneWidget);
    final left = await tester.runAsync(() => db.select(db.dreams).get());
    expect(left, isEmpty);
    expect(media.root.listSync(), isEmpty);
    await disposeTestApp(tester, db);
  });
}
