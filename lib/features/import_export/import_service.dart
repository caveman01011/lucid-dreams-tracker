import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/storage/media_paths.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/dream_repository.dart';
import 'import_candidate.dart';

enum PlanStatus { add, duplicate, skipped }

class PlannedItem {
  const PlannedItem(this.candidate, this.status, [this.reason]);
  final ImportCandidate candidate;
  final PlanStatus status;
  final String? reason;
}

class ImportPlan {
  const ImportPlan(this.items);
  final List<PlannedItem> items;

  int count(PlanStatus s) => items.where((i) => i.status == s).length;
  int get skippedAttachments =>
      items.fold(0, (n, i) => n + i.candidate.skippedAttachments);
  int get dateFallbacks => items.where((i) => i.candidate.dateFallback).length;
}

class ImportResult {
  const ImportResult({
    required this.batchId,
    required this.added,
    required this.audioRestored,
  });
  final String? batchId;
  final int added;

  /// Voice notes filled into dreams that were imported earlier without audio.
  final int audioRestored;
}

/// Preview, write and undo imports (spec §4.4.3, blueprint §6.1).
class ImportService {
  ImportService({
    required this.db,
    required this.repository,
    required this.media,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final AppDatabase db;
  final DreamRepository repository;
  final MediaPaths media;
  final DateTime Function() _now;
  static const _uuid = Uuid();

  /// How long Undo import stays available.
  static const undoWindow = Duration(hours: 24);

  /// Marks every candidate as add, duplicate or skipped. Writes nothing.
  Future<ImportPlan> plan(List<ImportCandidate> candidates) async {
    final rows = await db.select(db.dreams).get();
    final refs = {for (final r in rows) '${r.source.name}|${r.importRef}'};
    final ids = {for (final r in rows) r.id};
    final textKeys = {
      for (final r in rows)
        if (r.body.trim().isNotEmpty) '${r.dreamDate}|${r.body.trim()}',
    };

    final seenInFile = <String>{};
    return ImportPlan([
      for (final c in candidates)
        if (c.skipReason != null)
          PlannedItem(c, PlanStatus.skipped, c.skipReason)
        else if (c.isEmpty)
          PlannedItem(c, PlanStatus.skipped, 'Empty note')
        else if (refs.contains('${c.source.name}|${c.importRef}') ||
            (c.originalId != null && ids.contains(c.originalId)) ||
            (c.body.trim().isNotEmpty &&
                textKeys.contains('${c.dreamDate}|${c.body.trim()}')) ||
            !seenInFile.add('${c.dreamDate}|${c.body.trim()}|${c.title}'))
          PlannedItem(c, PlanStatus.duplicate, 'Already in your journal')
        else
          PlannedItem(c, PlanStatus.add),
    ]);
  }

  /// Writes [selected] candidates in one transaction (all or nothing).
  /// Audio from [zipPath] is extracted to a temp folder first and moved into
  /// place only after the database commit.
  Future<ImportResult> commit(
    List<ImportCandidate> selected, {
    String? zipPath,
    List<ImportCandidate> duplicates = const [],
  }) async {
    final batchId = _uuid.v4();
    final now = _now();
    final stage = Directory(p.join(media.tmp.path, 'import-$batchId'));
    final existingRecordingIds = {
      for (final r in await db.select(db.recordings).get()) r.id,
    };
    final existingDreamIds = {
      for (final r in await db.select(db.dreams).get()) r.id,
    };

    // Plan every file move up front.
    final moves = <({String archivePath, String staged, String finalRel})>[];
    final plannedRecordings = <ImportCandidate, List<_PlannedRecording>>{};
    for (final c in selected) {
      plannedRecordings[c] = [
        for (final r in c.recordings)
          _plan(r, existingRecordingIds, stage, moves, now, zipPath),
      ];
    }
    // Fill-in: dreams imported earlier from JSON without audio.
    final fills = <({String recordingId, String finalRel})>[];
    if (zipPath != null) {
      final missing = {
        for (final r in await (db.select(
          db.recordings,
        )..where((t) => t.relativePath.isNull())).get())
          r.id,
      };
      for (final c in duplicates) {
        for (final r in c.recordings) {
          if (r.archivePath == null || !missing.contains(r.id)) continue;
          final rel = MediaPaths.newRecordingPath(r.createdAt ?? now, id: r.id);
          moves.add((
            archivePath: r.archivePath!,
            staged: p.join(stage.path, '${r.id}.m4a'),
            finalRel: rel,
          ));
          fills.add((recordingId: r.id, finalRel: rel));
        }
      }
    }

    try {
      if (zipPath != null && moves.isNotEmpty) {
        await _extractInBackground(zipPath, [
          for (final m in moves) (m.archivePath, m.staged),
        ]);
      }

      await db.transaction(() async {
        if (selected.isNotEmpty) {
          await db
              .into(db.importBatches)
              .insert(
                ImportBatchesCompanion.insert(
                  id: batchId,
                  source: selected.first.source,
                  createdAt: now,
                  itemCount: selected.length,
                ),
              );
        }
        for (final c in selected) {
          final id =
              (c.originalId != null && existingDreamIds.add(c.originalId!))
              ? c.originalId!
              : _uuid.v4();
          await db
              .into(db.dreams)
              .insert(
                DreamsCompanion.insert(
                  id: id,
                  dreamDate: c.dreamDate,
                  createdAt: c.createdAt,
                  updatedAt: c.updatedAt,
                  title: Value(c.title),
                  body: Value(c.body),
                  isLucid: Value(c.isLucid),
                  lucidity: Value(c.lucidity),
                  vividness: Value(c.vividness),
                  mood: Value(c.mood),
                  isNightmare: Value(c.isNightmare),
                  isRecurring: Value(c.isRecurring),
                  isFavorite: Value(c.isFavorite),
                  source: c.source,
                  importRef: Value(c.importRef),
                  importBatchId: Value(batchId),
                ),
              );
          for (final (i, r) in plannedRecordings[c]!.indexed) {
            await db
                .into(db.recordings)
                .insert(
                  RecordingsCompanion.insert(
                    id: r.id,
                    dreamId: id,
                    relativePath: Value(r.finalRel),
                    durationMs: r.source.durationMs,
                    sizeBytes: r.source.sizeBytes,
                    sortIndex: i,
                    transcript: Value(r.source.transcript),
                    createdAt: r.source.createdAt ?? c.createdAt,
                  ),
                );
          }
          if (c.tags.isNotEmpty) await repository.setTags(id, c.tags);
          await repository.reindex(id);
        }
        for (final f in fills) {
          await (db.update(db.recordings)
                ..where((t) => t.id.equals(f.recordingId)))
              .write(RecordingsCompanion(relativePath: Value(f.finalRel)));
        }
      });

      for (final m in moves) {
        final src = File(m.staged);
        if (!await src.exists()) continue;
        final dest = File(media.resolve(m.finalRel));
        await dest.parent.create(recursive: true);
        await src.rename(dest.path);
      }
    } finally {
      if (await stage.exists()) await stage.delete(recursive: true);
    }

    return ImportResult(
      batchId: selected.isEmpty ? null : batchId,
      added: selected.length,
      audioRestored: fills.length,
    );
  }

  _PlannedRecording _plan(
    CandidateRecording r,
    Set<String> existingIds,
    Directory stage,
    List<({String archivePath, String staged, String finalRel})> moves,
    DateTime now,
    String? zipPath,
  ) {
    final id = existingIds.add(r.id) ? r.id : _uuid.v4();
    String? rel;
    if (zipPath != null && r.archivePath != null) {
      rel = MediaPaths.newRecordingPath(r.createdAt ?? now, id: id);
      moves.add((
        archivePath: r.archivePath!,
        staged: p.join(stage.path, '$id.m4a'),
        finalRel: rel,
      ));
    }
    return _PlannedRecording(id, r, rel);
  }

  // Static so the isolate closure captures only its arguments.
  static Future<void> _extractInBackground(
    String zipPath,
    List<(String, String)> pairs,
  ) => Isolate.run(() => _extract(zipPath, pairs));

  static void _extract(String zipPath, List<(String, String)> pairs) {
    final wanted = {for (final (a, s) in pairs) a: s};
    final input = InputFileStream(zipPath);
    try {
      final archive = ZipDecoder().decodeStream(input);
      for (final f in archive.files) {
        final dest = wanted[f.name];
        if (dest == null || !f.isFile) continue;
        Directory(p.dirname(dest)).createSync(recursive: true);
        final out = OutputFileStream(dest);
        f.writeContent(out);
        out.closeSync();
      }
    } finally {
      input.closeSync();
    }
  }

  /// The latest batch that can still be undone, if any.
  Future<ImportBatche?> undoableBatch() async {
    final since = _now().subtract(undoWindow);
    return (db.select(db.importBatches)
          ..where(
            (t) => t.undoneAt.isNull() & t.createdAt.isBiggerThanValue(since),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Deletes exactly the dreams created by [batchId] (spec §4.4.3).
  Future<int> undo(String batchId) async {
    final batch = await (db.select(
      db.importBatches,
    )..where((t) => t.id.equals(batchId))).getSingleOrNull();
    if (batch == null || batch.undoneAt != null) return 0;
    if (_now().difference(batch.createdAt) > undoWindow) return 0;
    final rows = await (db.select(
      db.dreams,
    )..where((t) => t.importBatchId.equals(batchId))).get();
    await repository.deleteManyForever(rows.map((r) => r.id).toList());
    await (db.update(db.importBatches)..where((t) => t.id.equals(batchId)))
        .write(ImportBatchesCompanion(undoneAt: Value(_now())));
    return rows.length;
  }
}

class _PlannedRecording {
  const _PlannedRecording(this.id, this.source, this.finalRel);
  final String id;
  final CandidateRecording source;
  final String? finalRel;
}
