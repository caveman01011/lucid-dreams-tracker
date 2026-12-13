import '../../models/enums.dart';
import 'import_candidate.dart';
import 'parsers/dates.dart';

/// "Dreams JSON" v1 (blueprint §6.3, documented in docs/BACKUP_FORMAT.md).
/// Used for JSON export/import and as `dreams.json` inside a backup ZIP.
abstract final class DreamsFormat {
  static const app = 'lucid-dreams-tracker';
  static const formatVersion = 1;

  static bool looksLikeDreamsFile(Object? json) =>
      json is Map && json['app'] == app && json['dreams'] is List;

  /// Builds the file. [dreams] are already plain maps (see ExportService).
  static Map<String, Object?> wrap(
    List<Map<String, Object?>> dreams,
    DateTime exportedAt,
  ) => {
    'app': app,
    'formatVersion': formatVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'dreams': dreams,
  };

  /// Parses a Dreams JSON object. [inZip] says whether audio may be present.
  /// Throws [UnsupportedFormatVersion] for files from a newer app.
  static List<ImportCandidate> parse(
    Map<String, Object?> json,
    DateTime importTime, {
    Set<String> archiveFiles = const {},
    bool fromZip = false,
  }) {
    final version = json['formatVersion'];
    if (version is int && version > formatVersion) {
      throw UnsupportedFormatVersion(version);
    }
    final out = <ImportCandidate>[];
    for (final raw in (json['dreams']! as List).whereType<Map>()) {
      final d = raw.cast<String, Object?>();
      final created = parseFlexibleDate(d['createdAt']);
      final createdAt = created ?? importTime;
      final dreamDate = parseDateOnly(d['dreamDate']) ?? localDate(createdAt);
      final id = d['id'] as String?;
      final recordings = <CandidateRecording>[];
      for (final r in (d['recordings'] as List? ?? const []).whereType<Map>()) {
        final file = r['file'] as String?;
        final archivePath = file != null && archiveFiles.contains(file)
            ? file
            : null;
        final rid = r['id'] as String?;
        if (rid == null) continue;
        recordings.add(
          CandidateRecording(
            id: rid,
            durationMs: (r['durationMs'] as num?)?.toInt() ?? 0,
            sizeBytes: (r['sizeBytes'] as num?)?.toInt() ?? 0,
            createdAt: parseFlexibleDate(r['createdAt']),
            transcript: r['transcript'] as String?,
            archivePath: archivePath,
          ),
        );
      }
      final mood = d['mood'] is String
          ? Mood.values.where((m) => m.name == d['mood']).firstOrNull
          : null;
      out.add(
        ImportCandidate(
          originalId: id,
          importRef: id ?? '${dreamDate.toIso8601String()}#${out.length}',
          source: fromZip ? DreamSource.importBackup : DreamSource.importJson,
          dreamDate: dreamDate,
          createdAt: createdAt,
          updatedAt: parseFlexibleDate(d['updatedAt']) ?? createdAt,
          title: d['title'] as String?,
          body: (d['body'] as String?) ?? '',
          isLucid: d['isLucid'] == true,
          lucidity: _rating(d['lucidity'], 0, 5),
          vividness: _rating(d['vividness'], 1, 5),
          mood: mood,
          isNightmare: d['isNightmare'] == true,
          isRecurring: d['isRecurring'] == true,
          isFavorite: d['isFavorite'] == true,
          tags: _strings(d['tags']),
          dreamSigns: _strings(d['dreamSigns']),
          recordings: recordings,
          dateFallback: created == null && d['dreamDate'] == null,
        ),
      );
    }
    return out;
  }

  static int? _rating(Object? v, int min, int max) {
    if (v is! num) return null;
    final i = v.round();
    return i < min || i > max ? null : i;
  }

  static List<String> _strings(Object? v) =>
      v is List ? v.whereType<String>().toList() : const [];
}

class UnsupportedFormatVersion implements Exception {
  UnsupportedFormatVersion(this.version);
  final int version;

  @override
  String toString() =>
      'This file was made by a newer version of the app (format $version). '
      'Update the app to import it.';
}
