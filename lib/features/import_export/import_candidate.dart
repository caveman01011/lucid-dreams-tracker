import '../../models/enums.dart';

/// A voice note found in an import file.
class CandidateRecording {
  const CandidateRecording({
    required this.id,
    required this.durationMs,
    this.sizeBytes = 0,
    this.createdAt,
    this.transcript,
    this.archivePath,
  });

  final String id;
  final int durationMs;
  final int sizeBytes;
  final DateTime? createdAt;
  final String? transcript;

  /// Path of the audio inside the ZIP being imported, if it's there.
  final String? archivePath;

  Map<String, Object?> toMap() => {
    'id': id,
    'durationMs': durationMs,
    'sizeBytes': sizeBytes,
    'createdAt': createdAt?.toIso8601String(),
    'transcript': transcript,
    'archivePath': archivePath,
  };

  static CandidateRecording fromMap(Map<String, Object?> m) =>
      CandidateRecording(
        id: m['id']! as String,
        durationMs: m['durationMs']! as int,
        sizeBytes: m['sizeBytes']! as int,
        createdAt: m['createdAt'] == null
            ? null
            : DateTime.parse(m['createdAt']! as String),
        transcript: m['transcript'] as String?,
        archivePath: m['archivePath'] as String?,
      );
}

/// One dream as read from an import file, before anything is written
/// (blueprint §6.1). Parsers are pure Dart and run in a background isolate.
class ImportCandidate {
  const ImportCandidate({
    required this.importRef,
    required this.source,
    required this.dreamDate,
    required this.createdAt,
    required this.updatedAt,
    this.originalId,
    this.title,
    this.body = '',
    this.isLucid = false,
    this.lucidity,
    this.vividness,
    this.mood,
    this.isNightmare = false,
    this.isRecurring = false,
    this.isFavorite = false,
    this.tags = const [],
    this.dreamSigns = const [],
    this.labels = const [],
    this.recordings = const [],
    this.skippedAttachments = 0,
    this.dateFallback = false,
    this.skipReason,
  });

  /// Id from this app's own format, kept when it's free (lossless restore).
  final String? originalId;
  final String importRef;
  final DreamSource source;
  final DateTime dreamDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? title;
  final String body;
  final bool isLucid;
  final int? lucidity;
  final int? vividness;
  final Mood? mood;
  final bool isNightmare;
  final bool isRecurring;
  final bool isFavorite;
  final List<String> tags;
  final List<String> dreamSigns;

  /// Keep labels, for the preview filter (they also become tags).
  final List<String> labels;
  final List<CandidateRecording> recordings;
  final int skippedAttachments;

  /// The date couldn't be read; import time was used (spec §4.4.2).
  final bool dateFallback;

  /// Set when the item must not be imported (e.g. in Keep's trash).
  final String? skipReason;

  bool get isEmpty =>
      body.trim().isEmpty &&
      (title?.trim().isEmpty ?? true) &&
      recordings.isEmpty;

  Map<String, Object?> toMap() => {
    'originalId': originalId,
    'importRef': importRef,
    'source': source.name,
    'dreamDate': dreamDate.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'title': title,
    'body': body,
    'isLucid': isLucid,
    'lucidity': lucidity,
    'vividness': vividness,
    'mood': mood?.name,
    'isNightmare': isNightmare,
    'isRecurring': isRecurring,
    'isFavorite': isFavorite,
    'tags': tags,
    'dreamSigns': dreamSigns,
    'labels': labels,
    'recordings': [for (final r in recordings) r.toMap()],
    'skippedAttachments': skippedAttachments,
    'dateFallback': dateFallback,
    'skipReason': skipReason,
  };

  static ImportCandidate fromMap(Map<String, Object?> m) => ImportCandidate(
    originalId: m['originalId'] as String?,
    importRef: m['importRef']! as String,
    source: DreamSource.values.byName(m['source']! as String),
    dreamDate: DateTime.parse(m['dreamDate']! as String),
    createdAt: DateTime.parse(m['createdAt']! as String),
    updatedAt: DateTime.parse(m['updatedAt']! as String),
    title: m['title'] as String?,
    body: m['body']! as String,
    isLucid: m['isLucid']! as bool,
    lucidity: m['lucidity'] as int?,
    vividness: m['vividness'] as int?,
    mood: m['mood'] == null ? null : Mood.values.byName(m['mood']! as String),
    isNightmare: m['isNightmare']! as bool,
    isRecurring: m['isRecurring']! as bool,
    isFavorite: m['isFavorite']! as bool,
    tags: (m['tags']! as List).cast<String>(),
    dreamSigns: (m['dreamSigns']! as List).cast<String>(),
    labels: (m['labels']! as List).cast<String>(),
    recordings: [
      for (final r in m['recordings']! as List)
        CandidateRecording.fromMap((r as Map).cast<String, Object?>()),
    ],
    skippedAttachments: m['skippedAttachments']! as int,
    dateFallback: m['dateFallback']! as bool,
    skipReason: m['skipReason'] as String?,
  );
}
