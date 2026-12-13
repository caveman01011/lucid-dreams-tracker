import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/data/repositories/dream_repository.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/test_app.dart';

void main() {
  testWidgets('Record FAB records, saves and lands on the dream', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 14, 6, 42);
    final recorder = FakeRecorder();
    final audio = FakeAudioBackend();
    final db = await pumpTestApp(
      tester,
      clock: () => now,
      recorder: recorder,
      audio: audio,
    );

    await tester.tap(find.text('Record'));
    await settleIO(tester);
    expect(recorder.calls, contains('start'));
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);

    now = now.add(const Duration(seconds: 12));
    await tester.tap(find.byIcon(Icons.stop_rounded));
    await settleIO(tester);
    await tester.pumpAndSettle();

    // Lands on the dream editor with the voice note.
    expect(find.byTooltip('Play voice note 1'), findsOneWidget);
    expect(find.text('0:12'), findsOneWidget);
    await tester.tap(find.byTooltip('Play voice note 1'));
    await settleIO(tester);
    expect(audio.calls.where((c) => c.startsWith('load ')), hasLength(1));
    expect(audio.calls, contains('play'));

    final repo = DreamRepository(db);
    final e = (await tester.runAsync(() => repo.watchJournal().first))!;
    expect(e.single.recordings.single.durationMs, 12000);

    await disposeTestApp(tester, db);
  });
}

/// Lets real file I/O finish between frames.
Future<void> settleIO(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}
