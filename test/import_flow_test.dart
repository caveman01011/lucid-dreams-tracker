import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/data/repositories/dream_repository.dart';

import 'helpers/fakes.dart';
import 'helpers/test_app.dart';

void main() {
  testWidgets('import Keep notes from settings, then undo', (tester) async {
    final paths = Directory(
      'test/fixtures/keep',
    ).listSync().map((f) => f.path).toList()..sort();
    final files = FakeFileGateway(picked: paths);
    final db = await pumpTestApp(tester, files: files);
    final repo = DreamRepository(db);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Import & export'), 200);
    await tester.tap(find.text('Import & export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import dreams'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose file'));
    await settle(tester);

    // "Dreams" label is pre-selected, so the Shopping note is filtered out.
    expect(find.text('Import 2 dreams'), findsOneWidget);
    await tester.tap(find.text('Import 2 dreams'));
    await settle(tester);
    expect(find.text('2 dreams imported'), findsOneWidget);
    expect(
      (await tester.runAsync(() => repo.watchJournal().first))!,
      hasLength(2),
    );

    await tester.tap(find.text('Undo import'));
    await settle(tester);
    expect(find.text('Import undone'), findsOneWidget);
    expect((await tester.runAsync(() => repo.watchJournal().first))!, isEmpty);

    await disposeTestApp(tester, db);
  });

  testWidgets('full backup export goes to Save to device', (tester) async {
    final files = FakeFileGateway();
    final db = await pumpTestApp(tester, files: files);
    await tester.runAsync(
      () => DreamRepository(db).createDream(body: 'Backup me'),
    );
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Import & export'), 200);
    await tester.tap(find.text('Import & export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full backup (.zip)'));
    await settle(tester);
    await tester.tap(find.text('Save to device'));
    await settle(tester);
    expect(files.saved.single, startsWith('dreams-backup_'));
    expect(find.textContaining('Last backup:'), findsOneWidget);
    await disposeTestApp(tester, db);
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(seconds: 1));
}
