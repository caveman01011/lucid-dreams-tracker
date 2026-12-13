import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:drift/drift.dart' show Value;
import 'package:lucidtracker/data/repositories/dream_repository.dart';
import 'package:lucidtracker/data/db/app_database.dart';

import 'helpers/test_app.dart';

Future<void> _checkGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}

void main() {
  for (final brightness in Brightness.values) {
    group(brightness.name, () => _suite(brightness));
  }
  group('200% text', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized()
              .platformDispatcher
              .textScaleFactorTestValue =
          2;
    });
    tearDown(() {
      TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
          .clearTextScaleFactorTestValue();
    });
    for (final (name, open) in <(String, Future<void> Function(WidgetTester))>[
      ('journal', (t) async {}),
      (
        'settings',
        (t) async {
          await t.tap(find.text('Settings').last);
          await t.pumpAndSettle();
        },
      ),
      (
        'write',
        (t) async {
          await t.tap(find.byIcon(Icons.edit_note_rounded).first);
          await t.pumpAndSettle();
        },
      ),
      (
        'record',
        (t) async {
          await t.tap(find.byIcon(Icons.mic_rounded));
          await t.pump(const Duration(milliseconds: 500));
        },
      ),
    ]) {
      testWidgets('$name lays out without overflow', (tester) async {
        final db = await pumpTestApp(tester, now: DateTime(2026, 12, 13, 9));
        await open(tester);
        expect(tester.takeException(), isNull);
        await disposeTestApp(tester, db);
      });
    }
    testWidgets('onboarding lays out without overflow', (tester) async {
      final db = await pumpTestApp(tester, onboarded: false);
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, db);
    });
  });
}

void _suite(Brightness brightness) {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized()
            .platformDispatcher
            .platformBrightnessTestValue =
        brightness;
  });
  tearDown(() {
    TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .clearPlatformBrightnessTestValue();
  });

  testWidgets('journal meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    final db = await pumpTestApp(tester, now: DateTime(2026, 12, 13, 9));
    await _checkGuidelines(tester);
    await disposeTestApp(tester, db);
    handle.dispose();
  });

  testWidgets('journal with dream cards meets accessibility guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final db = await pumpTestApp(tester, now: DateTime(2026, 12, 13, 9));
    final repo = DreamRepository(db, clock: () => DateTime(2026, 12, 13, 9));
    final a = await tester.runAsync(
      () => repo.createDream(
        title: 'The glass library',
        body: 'Shelves of water and a cat that read aloud.',
      ),
    );
    await tester.runAsync(() => repo.setTags(a!, ['library', 'cat']));
    await tester.runAsync(
      () => repo.updateDream(a!, const DreamsCompanion(isLucid: Value(true))),
    );
    await tester.runAsync(
      () => repo.createDream(body: 'Falling, then flying over the harbour.'),
    );
    await tester.pumpAndSettle();
    expect(find.text('The glass library'), findsOneWidget);
    await _checkGuidelines(tester);
    await disposeTestApp(tester, db);
    handle.dispose();
  });

  testWidgets('settings meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    final db = await pumpTestApp(tester, now: DateTime(2026, 12, 13, 9));
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    await _checkGuidelines(tester);
    await disposeTestApp(tester, db);
    handle.dispose();
  });

  testWidgets('write screen meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    final db = await pumpTestApp(tester, now: DateTime(2026, 12, 13, 9));
    await tester.tap(find.byIcon(Icons.edit_note_rounded).first);
    await tester.pumpAndSettle();
    await _checkGuidelines(tester);
    await disposeTestApp(tester, db);
    handle.dispose();
  });

  testWidgets('record screen meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    final db = await pumpTestApp(tester, now: DateTime(2026, 12, 13, 9));
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    await _checkGuidelines(tester);
    await disposeTestApp(tester, db);
    handle.dispose();
  });

  testWidgets('onboarding meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    final db = await pumpTestApp(tester, onboarded: false);
    await _checkGuidelines(tester);
    await disposeTestApp(tester, db);
    handle.dispose();
  });
}
