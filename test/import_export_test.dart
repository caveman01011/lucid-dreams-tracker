import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/core/storage/media_paths.dart';
import 'package:lucidtracker/data/db/app_database.dart';
import 'package:lucidtracker/data/repositories/dream_repository.dart';
import 'package:lucidtracker/data/repositories/settings_repository.dart';
import 'package:lucidtracker/features/import_export/export_service.dart';
import 'package:lucidtracker/features/import_export/import_detector.dart';
import 'package:lucidtracker/features/import_export/import_service.dart';
import 'package:lucidtracker/features/import_export/parsers/dates.dart';
import 'package:lucidtracker/features/import_export/parsers/generic_parser.dart';
import 'package:lucidtracker/models/enums.dart';

void main() {
  final now = DateTime(2026, 12, 14, 7);

  group('dates', () {
    test('detects seconds, millis and micros by magnitude', () {
      final t = DateTime.utc(2026, 12, 13, 6, 42);
      final s = t.millisecondsSinceEpoch ~/ 1000;
      expect(parseFlexibleDate(s)!.toUtc(), t);
      expect(parseFlexibleDate(t.millisecondsSinceEpoch)!.toUtc(), t);
      expect(parseFlexibleDate(t.microsecondsSinceEpoch)!.toUtc(), t);
      expect(parseFlexibleDate('$s')!.toUtc(), t);
      expect(parseFlexibleDate('2026-12-13T06:42:00Z')!.toUtc(), t);
      expect(parseFlexibleDate('yesterday'), isNull);
    });
  });

  group('Google Keep', () {
    final dir = Directory('test/fixtures/keep');
    final paths = dir.listSync().map((f) => f.path).toList()..sort();

    test('parses notes, skips trash, keeps labels and checklists', () {
      final d = ImportDetector.detect(paths, now);
      expect(d.kind, ImportKind.keep);
      expect(d.candidates, hasLength(5));
      final glass = d.candidates.firstWhere((c) => c.title == 'Glass city');
      expect(glass.body, contains('city made of glass'));
      expect(glass.isFavorite, isTrue);
      expect(glass.tags, ['Dreams']);
      expect(glass.importRef, 'text_note');
      expect(glass.source, DreamSource.importKeep);
      expect(
        glass.createdAt,
        DateTime.fromMicrosecondsSinceEpoch(1765608130000000),
      );
      final list = d.candidates.firstWhere((c) => c.title == 'Dream signs');
      expect(list.body, '- [x] teeth\n- [ ] school');
      final trashed = d.candidates.firstWhere((c) => c.body == 'old dream');
      expect(trashed.skipReason, 'In Keep trash');
      final audio = d.candidates.firstWhere((c) => c.body.contains('Ünïcode'));
      expect(audio.skippedAttachments, 1);
    });

    test('reads a Takeout ZIP', () {
      final tmp = Directory.systemTemp.createTempSync('takeout');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final zipPath = '${tmp.path}/takeout.zip';
      final enc = ZipFileEncoder()..create(zipPath);
      for (final p in paths) {
        enc.addFileSync(File(p), 'Takeout/Keep/${p.split('/').last}');
      }
      enc.addArchiveFile(ArchiveFile.bytes('Takeout/Keep/x.html', [1, 2]));
      enc.closeSync();
      final d = ImportDetector.detect([zipPath], now);
      expect(d.kind, ImportKind.keep);
      expect(d.candidates, hasLength(5));
    });
  });

  group('generic JSON', () {
    test('finds entries and suggests a mapping', () {
      final json = {
        'version': 2,
        'entries': [
          {'name': 'Ocean', 'content': 'Swimming', 'created': 1765608130},
          {'name': 'Bad', 'content': 'x', 'created': 'not a date'},
        ],
      };
      final entries = GenericParser.findEntries(json)!;
      final keys = GenericParser.keysOf(entries);
      final m = GenericParser.suggest(keys)!;
      expect(m.body, 'content');
      expect(m.title, 'name');
      expect(m.date, 'created');
      final c = GenericParser.parse(entries, m, now);
      expect(c.first.title, 'Ocean');
      expect(c.first.dateFallback, isFalse);
      expect(c.last.dateFallback, isTrue);
      expect(c.last.createdAt, now);
    });
  });

  group('import service', () {
    late AppDatabase db;
    late DreamRepository repo;
    late ImportService service;
    late Directory tmp;
    late MediaPaths media;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      tmp = Directory.systemTemp.createTempSync('import');
      media = MediaPaths(Directory('${tmp.path}/media'));
      repo = DreamRepository(db, media: media, clock: () => now);
      service = ImportService(
        db: db,
        repository: repo,
        media: media,
        clock: () => now,
      );
    });
    tearDown(() async {
      await db.close();
      tmp.deleteSync(recursive: true);
    });

    test('previews, imports in one batch, dedupes, and undoes', () async {
      final paths = Directory(
        'test/fixtures/keep',
      ).listSync().map((f) => f.path).toList()..sort();
      final d = ImportDetector.detect(paths, now);
      final plan = await service.plan(d.candidates);
      expect(plan.count(PlanStatus.add), 3);
      expect(plan.count(PlanStatus.skipped), 2); // trash + empty
      final toAdd = [
        for (final i in plan.items)
          if (i.status == PlanStatus.add) i.candidate,
      ];
      final result = await service.commit(toAdd);
      expect(result.added, 3);
      final journal = await repo.watchJournal().first;
      expect(journal, hasLength(3));
      expect(journal.expand((e) => e.tags), contains('dreams'));

      // Importing again finds only duplicates.
      final again = await service.plan(d.candidates);
      expect(again.count(PlanStatus.add), 0);
      expect(again.count(PlanStatus.duplicate), 3);

      expect((await service.undoableBatch())!.id, result.batchId);
      expect(await service.undo(result.batchId!), 3);
      expect(await repo.watchJournal().first, isEmpty);
      expect(await service.undoableBatch(), isNull);
    });

    test('export JSON → import on an empty phone is lossless', () async {
      final id = await repo.createDream(
        title: 'Flying',
        body: 'Over the old school',
        dreamDate: DateTime(2026, 12, 13),
      );
      await repo.updateDream(
        id,
        const DreamsCompanion(
          isLucid: Value(true),
          lucidity: Value(3),
          vividness: Value(4),
          mood: Value(Mood.positive),
          isFavorite: Value(true),
        ),
      );
      await repo.setTags(id, ['flying', 'school']);
      await _addRecording(repo, media, id, 'rec1', now);

      final exporter = ExportService(
        repository: repo,
        media: media,
        settings: SettingsRepository(db),
        clock: () => now,
      );
      final json = await exporter.exportJson();
      expect(json.fileName, 'dreams_2026-12-14.json');
      final zip = await exporter.exportBackupZip();

      // Fresh phone.
      final db2 = AppDatabase(NativeDatabase.memory());
      addTearDown(db2.close);
      final media2 = MediaPaths(Directory('${tmp.path}/media2'));
      final repo2 = DreamRepository(db2, media: media2, clock: () => now);
      final service2 = ImportService(
        db: db2,
        repository: repo2,
        media: media2,
        clock: () => now,
      );

      // 1. JSON only: text + metadata, audio marked as not included.
      final dj = ImportDetector.detect([json.path], now);
      expect(dj.kind, ImportKind.dreamsJson);
      await service2.commit(dj.candidates);
      var e = (await repo2.getDream(id))!;
      expect(e.dream.title, 'Flying');
      expect(e.dream.dreamDate, DateTime(2026, 12, 13));
      expect(e.dream.isLucid, isTrue);
      expect(e.dream.lucidity, 3);
      expect(e.dream.mood, Mood.positive);
      expect(e.tags, ['flying', 'school']);
      expect(e.recordings.single.id, 'rec1');
      expect(e.recordings.single.relativePath, isNull);

      // 2. ZIP of the same dreams fills the audio in.
      final dz = ImportDetector.detect([zip.path], now);
      expect(dz.kind, ImportKind.backupZip);
      final plan = await service2.plan(dz.candidates);
      expect(plan.count(PlanStatus.duplicate), 1);
      final result = await service2.commit(
        const [],
        zipPath: dz.zipPath,
        duplicates: [for (final i in plan.items) i.candidate],
      );
      expect(result.audioRestored, 1);
      e = (await repo2.getDream(id))!;
      final rel = e.recordings.single.relativePath!;
      expect(File(media2.resolve(rel)).readAsBytesSync(), hasLength(5000));
    });

    test('a file from a newer app version is refused', () {
      final f = File('${tmp.path}/new.json')
        ..writeAsStringSync(
          jsonEncode({
            'app': 'lucid-dreams-tracker',
            'formatVersion': 99,
            'dreams': [],
          }),
        );
      final d = ImportDetector.detect([f.path], now);
      expect(d.kind, ImportKind.unknown);
      expect(d.error, contains('newer version'));
    });

    test('voice note file names', () async {
      final id = await repo.createDream(body: 'x');
      await _addRecording(repo, media, id, 'r', DateTime(2026, 12, 13, 6, 42));
      final r = (await repo.getDream(id))!.recordings.single;
      expect(FileNamer.voiceNote(r), 'dream_2026-12-13_0642_1.m4a');
      expect(
        FileNamer.slugify('  Flying: över the "school"! '),
        'flying-ver-the-school',
      );
    });
  });
}

Future<void> _addRecording(
  DreamRepository repo,
  MediaPaths media,
  String dreamId,
  String id,
  DateTime at,
) async {
  final rel = MediaPaths.newRecordingPath(at, id: id);
  final f = File(media.resolve(rel));
  f.parent.createSync(recursive: true);
  f.writeAsBytesSync(List.filled(5000, 3));
  await repo.addRecording(
    dreamId: dreamId,
    recordingId: id,
    relativePath: rel,
    durationMs: 4000,
    sizeBytes: 5000,
    createdAt: at,
  );
}
