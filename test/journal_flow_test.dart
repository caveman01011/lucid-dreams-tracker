import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/data/repositories/dream_repository.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/test_app.dart';

void main() {
  final now = DateTime(2026, 12, 14, 6, 40);

  testWidgets('write a dream, see it in the journal, search, delete', (
    tester,
  ) async {
    final db = await pumpTestApp(tester, now: now);
    final repo = DreamRepository(db, clock: () => now);

    // Write via the app bar action (text-first flow).
    await tester.tap(find.byTooltip('Write a dream'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'What did you dream?'),
      'Flying over the old school\nThe roof was made of clouds',
    );
    // Autosave after 2 s idle.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(await repo.watchJournal().first, hasLength(1));

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Flying over the old school'), findsOneWidget);
    expect(find.text('LAST NIGHT'), findsOneWidget);
    expect(find.text('1 night'), findsOneWidget);

    // Search.
    await tester.enterText(find.byType(SearchBar), 'zebra');
    await tester.pumpAndSettle();
    expect(find.text('No dreams match'), findsOneWidget);
    await tester.enterText(find.byType(SearchBar), 'roo');
    await tester.pumpAndSettle();
    expect(find.text('Flying over the old school'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();

    // Swipe to delete, then undo.
    await tester.drag(
      find.text('Flying over the old school'),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Moved to Recently deleted'), findsOneWidget);
    expect(await repo.watchJournal().first, isEmpty);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(await repo.watchJournal().first, hasLength(1));
    await disposeTestApp(tester, db);
  });

  testWidgets('leaving an empty new dream keeps nothing', (tester) async {
    final db = await pumpTestApp(tester, now: now);
    await tester.tap(find.byTooltip('Write a dream'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(await db.select(db.dreams).get(), isEmpty);
    await disposeTestApp(tester, db);
  });

  testWidgets('editing flags and tags on a dream', (tester) async {
    final db = await pumpTestApp(tester, now: now);
    final repo = DreamRepository(db, clock: () => now);
    await tester.runAsync(() => repo.createDream(body: 'Teeth falling out'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Teeth falling out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Nightmare'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Tag'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Teeth');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    final e = (await repo.watchJournal().first).single;
    expect(e.dream.isNightmare, isTrue);
    expect(e.tags, ['teeth']);
    await disposeTestApp(tester, db);
  });
}
