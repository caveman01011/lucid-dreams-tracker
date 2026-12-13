import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/core/storage/media_paths.dart';
import 'package:lucidtracker/data/db/app_database.dart';
import 'package:lucidtracker/data/repositories/dream_repository.dart';
import 'package:lucidtracker/features/capture/recorder_service.dart';
import 'package:lucidtracker/features/capture/recording_recovery.dart';
import 'package:lucidtracker/features/capture/recording_session.dart';

import 'helpers/fakes.dart';

void main() {
  late AppDatabase db;
  late DreamRepository repo;
  late MediaPaths media;
  late Directory dir;
  late DateTime now;
  late FakeRecorder recorder;

  setUp(() {
    now = DateTime(2026, 12, 14, 6, 42);
    db = AppDatabase(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('rec_test');
    media = MediaPaths(dir);
    repo = DreamRepository(db, media: media, clock: () => now);
    recorder = FakeRecorder();
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  RecordingSession session({String? dreamId}) => RecordingSession(
    recorder: recorder,
    repository: repo,
    media: media,
    quality: AudioQuality.standard,
    dreamId: dreamId,
    clock: () => now,
  );

  test('records, pauses and saves a voice dream for today', () async {
    final s = session();
    await s.start();
    expect(s.phase, RecordingPhase.recording);
    now = now.add(const Duration(seconds: 20));
    await s.pause();
    now = now.add(const Duration(minutes: 5)); // paused time doesn't count
    await s.resume();
    now = now.add(const Duration(seconds: 10));
    final dreamId = await s.stopAndSave();

    expect(s.phase, RecordingPhase.saved);
    final e = (await repo.getDream(dreamId!))!;
    expect(e.dream.dreamDate, DateTime(2026, 12, 14));
    final r = e.recordings.single;
    expect(r.durationMs, 30000);
    expect(r.relativePath, startsWith('recordings/2026/12/'));
    expect(r.relativePath, endsWith('.m4a'));
    expect(File(media.resolve(r.relativePath!)).existsSync(), isTrue);
    expect(media.tmp.listSync(), isEmpty);
    s.dispose();
  });

  test('recordings shorter than a second are discarded', () async {
    final s = session();
    await s.start();
    now = now.add(const Duration(milliseconds: 600));
    expect(await s.stopAndSave(), isNull);
    expect(s.phase, RecordingPhase.discarded);
    expect(await db.select(db.dreams).get(), isEmpty);
    expect(media.tmp.listSync(), isEmpty);
    s.dispose();
  });

  test('adds a second voice note to an existing dream in order', () async {
    final id = await repo.createDream(body: 'text first');
    for (var i = 0; i < 2; i++) {
      final s = session(dreamId: id);
      await s.start();
      now = now.add(const Duration(seconds: 5));
      await s.stopAndSave();
      s.dispose();
    }
    final recs = (await repo.getDream(id))!.recordings;
    expect(recs.map((r) => r.sortIndex), [0, 1]);
  });

  test('an interruption stops and saves', () async {
    final s = session();
    await s.start();
    now = now.add(const Duration(seconds: 8));
    recorder.interruptCtrl.add(null);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(s.phase, RecordingPhase.saved);
    expect(await db.select(db.recordings).get(), hasLength(1));
    s.dispose();
  });

  test('stops automatically at 15 minutes', () async {
    final s = session();
    await s.start();
    now = now.add(const Duration(minutes: 14, seconds: 1));
    expect(s.nearLimit, isTrue);
    now = now.add(const Duration(minutes: 1));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(s.phase, RecordingPhase.saved);
    s.dispose();
  });

  test('without mic permission nothing is recorded', () async {
    recorder.permission = false;
    final s = session();
    await s.start();
    expect(s.phase, RecordingPhase.permissionDenied);
    expect(recorder.calls, isEmpty);
    s.dispose();
  });

  test('discard deletes the temp file', () async {
    final s = session();
    await s.start();
    await s.discard();
    expect(s.phase, RecordingPhase.discarded);
    expect(media.tmp.listSync(), isEmpty);
    s.dispose();
  });

  test('deleting a voice note removes its file', () async {
    final s = session();
    await s.start();
    now = now.add(const Duration(seconds: 3));
    final id = await s.stopAndSave();
    s.dispose();
    final r = (await repo.getDream(id!))!.recordings.single;
    await repo.deleteRecording(r.id);
    expect(File(media.resolve(r.relativePath!)).existsSync(), isFalse);
    expect((await repo.getDream(id))!.recordings, isEmpty);
  });

  test('recovers interrupted recordings left in tmp', () async {
    await media.tmp.create(recursive: true);
    File('${media.tmp.path}/abc.m4a').writeAsBytesSync(List.filled(10000, 1));
    File('${media.tmp.path}/tiny.m4a').writeAsBytesSync(List.filled(10, 1));
    final ids = await RecordingRecovery(
      media: media,
      repository: repo,
      probeDurationMs: (_) async => 42000,
    ).run();
    expect(ids, hasLength(1));
    final e = (await repo.getDream(ids.single))!;
    expect(e.dream.title, 'Recovered voice note');
    expect(e.recordings.single.id, 'abc');
    expect(e.recordings.single.durationMs, 42000);
    expect(media.tmp.listSync(), isEmpty);
  });
}
