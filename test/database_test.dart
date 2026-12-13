import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/data/db/app_database.dart';
import 'package:lucidtracker/models/enums.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('creates schema and stores a dream with a recording', () async {
    final now = DateTime(2026, 12, 13, 6, 42);
    await db
        .into(db.dreams)
        .insert(
          DreamsCompanion.insert(
            id: 'd1',
            dreamDate: DateTime(2026, 12, 13),
            createdAt: now,
            updatedAt: now,
            source: DreamSource.app,
            body: const Value('Flying over the old school'),
          ),
        );
    await db
        .into(db.recordings)
        .insert(
          RecordingsCompanion.insert(
            id: 'r1',
            dreamId: 'd1',
            relativePath: const Value('recordings/2026/12/r1.m4a'),
            durationMs: 83000,
            sizeBytes: 664000,
            sortIndex: 0,
            createdAt: now,
          ),
        );

    final dream = await db.select(db.dreams).getSingle();
    expect(dream.body, 'Flying over the old school');
    expect(dream.source, DreamSource.app);
    expect(dream.isLucid, isFalse);

    // Recordings cascade with their dream.
    await db.delete(db.dreams).go();
    expect(await db.select(db.recordings).get(), isEmpty);
  });
}
