import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/storage/media_paths.dart';
import '../../core/utils/dates.dart';
import '../../models/dream_entry.dart';
import '../../models/enums.dart';
import '../db/app_database.dart';

/// The only way the UI reads or writes dreams (blueprint §2 rules).
/// Everything is local: a SQLite file plus media files on the device.
class DreamRepository {
  DreamRepository(this._db, {this.media, DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final AppDatabase _db;

  /// Where recordings and attachments live; null in pure database tests.
  final MediaPaths? media;
  final DateTime Function() _now;
  static const _uuid = Uuid();

  /// Days a deleted dream stays in Recently deleted (spec §3.5).
  static const trashDays = 30;

  // ---------------------------------------------------------------- reads

  Stream<List<DreamEntry>> watchJournal([
    DreamFilter filter = const DreamFilter(),
  ]) {
    final d = _db.dreams;
    final q = _db.select(d)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.dreamDate),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    if (filter.lucidOnly) q.where((t) => t.isLucid.equals(true));
    if (filter.favoritesOnly) q.where((t) => t.isFavorite.equals(true));
    if (filter.nightmaresOnly) q.where((t) => t.isNightmare.equals(true));
    if (filter.hasVoiceOnly) {
      q.where(
        (t) => existsQuery(
          _db.select(_db.recordings)..where((r) => r.dreamId.equalsExp(t.id)),
        ),
      );
    }
    if (filter.tag != null) {
      q.where(
        (t) => existsQuery(
          _db.select(_db.dreamTags).join([
            innerJoin(_db.tags, _db.tags.id.equalsExp(_db.dreamTags.tagId)),
          ])..where(
            _db.dreamTags.dreamId.equalsExp(t.id) &
                _db.tags.name.equals(filter.tag!),
          ),
        ),
      );
    }

    return q.watch().asyncMap((rows) async {
      if (filter.query.trim().isNotEmpty) {
        final ids = await searchIds(filter.query);
        rows = rows.where((r) => ids.contains(r.id)).toList();
      }
      return _hydrate(rows);
    });
  }

  Stream<DreamEntry?> watchDream(String id) =>
      (_db.select(_db.dreams)..where((t) => t.id.equals(id)))
          .watchSingleOrNull()
          .asyncMap((row) async {
            if (row == null) return null;
            return (await _hydrate([row])).single;
          });

  Future<DreamEntry?> getDream(String id) => watchDream(id).first;

  Stream<List<DreamEntry>> watchTrash() {
    final q = _db.select(_db.dreams)
      ..where((t) => t.deletedAt.isNotNull())
      ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]);
    return q.watch().asyncMap(_hydrate);
  }

  /// All tag names in use by dreams that aren't deleted, alphabetically.
  Stream<List<String>> watchTagNames() {
    final query = _db.customSelect(
      'SELECT DISTINCT t.name AS name FROM tags t '
      'JOIN dream_tags dt ON dt.tag_id = t.id '
      'JOIN dreams d ON d.id = dt.dream_id '
      "WHERE d.deleted_at IS NULL AND t.kind = 'tag' ORDER BY t.name",
      readsFrom: {_db.tags, _db.dreamTags, _db.dreams},
    );
    return query.watch().map(
      (rows) => rows.map((r) => r.read<String>('name')).toList(),
    );
  }

  /// Lightweight rows for streaks and the home-screen widget.
  Stream<List<({DateTime dreamDate, DreamSource source, DateTime createdAt})>>
  watchNights() {
    final q = _db.selectOnly(_db.dreams)
      ..addColumns([
        _db.dreams.dreamDate,
        _db.dreams.source,
        _db.dreams.createdAt,
      ])
      ..where(_db.dreams.deletedAt.isNull());
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          (
            dreamDate: r.read(_db.dreams.dreamDate)!,
            source: _db.dreams.source.converter.fromSql(
              r.read(_db.dreams.source)!,
            ),
            createdAt: r.read(_db.dreams.createdAt)!,
          ),
      ],
    );
  }

  /// Prefix full-text search (blueprint §3.2). Returns matching dream ids.
  Future<Set<String>> searchIds(String query) async {
    final match = ftsQuery(query);
    if (match == null) return {};
    final rows = await _db
        .customSelect(
          'SELECT dream_id FROM dreams_fts WHERE dreams_fts MATCH ?',
          variables: [Variable.withString(match)],
        )
        .get();
    return rows.map((r) => r.read<String>('dream_id')).toSet();
  }

  /// Turns user input into a safe FTS5 query: every word becomes a quoted
  /// prefix term, so punctuation can't break the syntax.
  static String? ftsQuery(String input) {
    final terms = input
        .toLowerCase()
        .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
        .where((t) => t.isNotEmpty)
        .map((t) => '"$t"*')
        .toList();
    return terms.isEmpty ? null : terms.join(' ');
  }

  Future<List<DreamEntry>> _hydrate(List<Dream> rows) async {
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r.id).toList();

    final tagRows =
        await (_db.select(_db.dreamTags).join([
                innerJoin(_db.tags, _db.tags.id.equalsExp(_db.dreamTags.tagId)),
              ])
              ..where(_db.dreamTags.dreamId.isIn(ids))
              ..orderBy([OrderingTerm.asc(_db.tags.name)]))
            .get();
    final tags = <String, List<String>>{};
    for (final r in tagRows) {
      final tag = r.readTable(_db.tags);
      if (tag.kind != TagKind.tag) continue;
      tags
          .putIfAbsent(r.readTable(_db.dreamTags).dreamId, () => [])
          .add(tag.name);
    }

    final recs =
        await (_db.select(_db.recordings)
              ..where((t) => t.dreamId.isIn(ids))
              ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
            .get();
    final byDream = <String, List<Recording>>{};
    for (final r in recs) {
      byDream.putIfAbsent(r.dreamId, () => []).add(r);
    }

    return [
      for (final d in rows)
        DreamEntry(
          dream: d,
          tags: tags[d.id] ?? const [],
          recordings: byDream[d.id] ?? const [],
        ),
    ];
  }

  // --------------------------------------------------------------- writes

  /// Creates a dream for today's wake-up date (spec §3.1) and returns its id.
  Future<String> createDream({
    String body = '',
    String? title,
    DateTime? dreamDate,
    DreamSource source = DreamSource.app,
  }) async {
    final id = _uuid.v4();
    final now = _now();
    await _db.transaction(() async {
      await _db
          .into(_db.dreams)
          .insert(
            DreamsCompanion.insert(
              id: id,
              dreamDate: dateOnly(dreamDate ?? defaultDreamDate(now)),
              createdAt: now,
              updatedAt: now,
              source: source,
              title: Value(title),
              body: Value(body),
            ),
          );
      await reindex(id);
    });
    return id;
  }

  /// Applies [changes] and bumps `updatedAt`.
  Future<void> updateDream(String id, DreamsCompanion changes) =>
      _db.transaction(() async {
        var c = changes.copyWith(updatedAt: Value(_now()));
        if (c.dreamDate.present) {
          c = c.copyWith(dreamDate: Value(dateOnly(c.dreamDate.value)));
        }
        await (_db.update(_db.dreams)..where((t) => t.id.equals(id))).write(c);
        await reindex(id);
      });

  /// Replaces a dream's tags. Tags are trimmed, lowercased, deduplicated.
  Future<void> setTags(String id, Iterable<String> names) =>
      _db.transaction(() async {
        final clean = normalizeTags(names);
        await (_db.delete(_db.dreamTags)..where(
              (t) =>
                  t.dreamId.equals(id) &
                  t.tagId.isInQuery(
                    _db.selectOnly(_db.tags)
                      ..addColumns([_db.tags.id])
                      ..where(_db.tags.kind.equalsValue(TagKind.tag)),
                  ),
            ))
            .go();
        for (final name in clean) {
          final tagId = await _tagId(name, TagKind.tag);
          await _db
              .into(_db.dreamTags)
              .insert(
                DreamTagsCompanion.insert(dreamId: id, tagId: tagId),
                mode: InsertMode.insertOrIgnore,
              );
        }
        await (_db.update(_db.dreams)..where((t) => t.id.equals(id))).write(
          DreamsCompanion(updatedAt: Value(_now())),
        );
        await reindex(id);
      });

  static List<String> normalizeTags(Iterable<String> names) {
    final seen = <String>{};
    return [
      for (final n in names.map((n) => n.trim().toLowerCase()))
        if (n.isNotEmpty && seen.add(n)) n,
    ];
  }

  Future<String> _tagId(String name, TagKind kind) async {
    final existing =
        await (_db.select(_db.tags)
              ..where((t) => t.name.equals(name) & t.kind.equalsValue(kind)))
            .getSingleOrNull();
    if (existing != null) return existing.id;
    final id = _uuid.v4();
    await _db
        .into(_db.tags)
        .insert(TagsCompanion.insert(id: id, name: name, kind: kind));
    return id;
  }

  /// Attaches a finished voice note to [dreamId], or to a new dream for
  /// today if [dreamId] is null. [relativePath] must already exist under the
  /// media root. Returns the dream id.
  Future<String> addRecording({
    String? dreamId,
    required String recordingId,
    required String relativePath,
    required int durationMs,
    required int sizeBytes,
    DateTime? createdAt,
    String? title,
  }) async {
    final now = createdAt ?? _now();
    return _db.transaction(() async {
      final id = dreamId ?? _uuid.v4();
      if (dreamId == null) {
        await _db
            .into(_db.dreams)
            .insert(
              DreamsCompanion.insert(
                id: id,
                dreamDate: defaultDreamDate(now),
                createdAt: now,
                updatedAt: now,
                source: DreamSource.app,
                title: Value(title),
              ),
            );
      }
      final maxIndex = _db.recordings.sortIndex.max();
      final last =
          await (_db.selectOnly(_db.recordings)
                ..addColumns([maxIndex])
                ..where(_db.recordings.dreamId.equals(id)))
              .map((r) => r.read(maxIndex))
              .getSingle();
      await _db
          .into(_db.recordings)
          .insert(
            RecordingsCompanion.insert(
              id: recordingId,
              dreamId: id,
              relativePath: Value(relativePath),
              durationMs: durationMs,
              sizeBytes: sizeBytes,
              sortIndex: (last ?? -1) + 1,
              createdAt: now,
            ),
          );
      await (_db.update(_db.dreams)..where((t) => t.id.equals(id))).write(
        DreamsCompanion(updatedAt: Value(_now())),
      );
      return id;
    });
  }

  /// Deletes one voice note immediately (spec §3.5: no trash for a single
  /// recording; the UI asks for confirmation first).
  Future<void> deleteRecording(String recordingId) async {
    final rec = await (_db.select(
      _db.recordings,
    )..where((t) => t.id.equals(recordingId))).getSingleOrNull();
    if (rec == null) return;
    await _db.transaction(() async {
      await (_db.delete(
        _db.recordings,
      )..where((t) => t.id.equals(recordingId))).go();
      await (_db.update(_db.dreams)..where((t) => t.id.equals(rec.dreamId)))
          .write(DreamsCompanion(updatedAt: Value(_now())));
      await reindex(rec.dreamId);
    });
    final media = this.media;
    final rel = rec.relativePath;
    if (media != null && rel != null) {
      final f = File(media.resolve(rel));
      if (await f.exists()) await f.delete();
    }
  }

  /// Spec §3.1 validation: a dream needs text, a title, a recording or an
  /// attachment. Returns true if the dream was empty and has been removed.
  Future<bool> discardIfEmpty(String id) async {
    final entry = await getDream(id);
    if (entry == null) return true;
    final d = entry.dream;
    final attachments = await (_db.select(
      _db.attachments,
    )..where((t) => t.dreamId.equals(id))).get();
    final empty =
        d.body.trim().isEmpty &&
        (d.title?.trim().isEmpty ?? true) &&
        entry.recordings.isEmpty &&
        attachments.isEmpty;
    if (empty) await _hardDelete([id]);
    return empty;
  }

  /// Moves a dream to Recently deleted (spec §3.5).
  Future<void> moveToTrash(String id) =>
      (_db.update(_db.dreams)..where((t) => t.id.equals(id))).write(
        DreamsCompanion(deletedAt: Value(_now())),
      );

  Future<void> restore(String id) =>
      (_db.update(_db.dreams)..where((t) => t.id.equals(id))).write(
        const DreamsCompanion(deletedAt: Value(null)),
      );

  Future<void> deleteForever(String id) => _hardDelete([id]);

  /// Permanently deletes several dreams and their media files.
  Future<void> deleteManyForever(List<String> ids) => _hardDelete(ids);

  Future<void> emptyTrash() async {
    final rows = await (_db.select(
      _db.dreams,
    )..where((t) => t.deletedAt.isNotNull())).get();
    await _hardDelete(rows.map((r) => r.id).toList());
  }

  /// Permanently removes dreams deleted more than 30 days ago, with their
  /// media files (blueprint §3.5). Returns how many were purged.
  Future<int> purgeExpiredTrash() async {
    final cutoff = _now().subtract(const Duration(days: trashDays));
    final rows = await (_db.select(
      _db.dreams,
    )..where((t) => t.deletedAt.isSmallerThanValue(cutoff))).get();
    await _hardDelete(rows.map((r) => r.id).toList());
    return rows.length;
  }

  Future<void> _hardDelete(List<String> ids) async {
    if (ids.isEmpty) return;
    final files = <String>[];
    await _db.transaction(() async {
      final recs = await (_db.select(
        _db.recordings,
      )..where((t) => t.dreamId.isIn(ids))).get();
      final atts = await (_db.select(
        _db.attachments,
      )..where((t) => t.dreamId.isIn(ids))).get();
      files
        ..addAll(recs.map((r) => r.relativePath).whereType<String>())
        ..addAll(atts.map((a) => a.relativePath));
      await (_db.delete(_db.dreams)..where((t) => t.id.isIn(ids))).go();
      for (final id in ids) {
        await _db.customStatement('DELETE FROM dreams_fts WHERE dream_id = ?', [
          id,
        ]);
      }
    });
    // Files go after the DB commit; an orphan sweep catches any leftovers.
    final media = this.media;
    if (media == null) return;
    for (final rel in files) {
      final f = File(media.resolve(rel));
      if (await f.exists()) await f.delete();
    }
  }

  /// Rebuilds the search row for one dream. Call inside a transaction.
  Future<void> reindex(String id) async {
    await _db.customStatement('DELETE FROM dreams_fts WHERE dream_id = ?', [
      id,
    ]);
    await _db.customStatement(
      'INSERT INTO dreams_fts (dream_id, title, body, tags, transcripts) '
      'SELECT d.id, COALESCE(d.title, \'\'), d.body, '
      '  COALESCE((SELECT group_concat(t.name, \' \') FROM dream_tags dt '
      '    JOIN tags t ON t.id = dt.tag_id WHERE dt.dream_id = d.id), \'\'), '
      '  COALESCE((SELECT group_concat(r.transcript, \' \') FROM recordings r '
      '    WHERE r.dream_id = d.id), \'\') '
      'FROM dreams d WHERE d.id = ?',
      [id],
    );
  }
}
