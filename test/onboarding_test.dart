import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/data/repositories/settings_repository.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/test_app.dart';

void main() {
  testWidgets('first launch shows onboarding and Skip opens the journal', (
    tester,
  ) async {
    final db = await pumpTestApp(tester, onboarded: false);
    expect(find.text('Remember your dreams'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Journal'), findsWidgets);
    expect(
      await SettingsRepository(db).read(SettingsKeys.onboardingDone),
      'true',
    );
    await disposeTestApp(tester, db);
  });

  testWidgets('the reminder page turns on reminders', (tester) async {
    final notifications = FakeNotifications();
    final db = await pumpTestApp(
      tester,
      onboarded: false,
      now: DateTime(2026, 12, 13, 6),
      notifications: notifications,
    );
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(notifications.scheduled, hasLength(7));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('Journal'), findsWidgets);
    await disposeTestApp(tester, db);
  });
}
