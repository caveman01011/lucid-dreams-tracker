import 'dart:convert';

import '../../../models/enums.dart';
import '../import_candidate.dart';
import 'dates.dart';

/// Google Keep Takeout notes (spec §4.4.1, blueprint §6.2). One JSON file per
/// note; every field is optional so a changed Takeout format degrades
/// gracefully.
abstract final class KeepParser {
  /// True if [json] looks like a single Keep note.
  static bool looksLikeKeepNote(Object? json) =>
      json is Map &&
      (json.containsKey('createdTimestampUsec') ||
          json.containsKey('userEditedTimestampUsec')) &&
      (json.containsKey('textContent') ||
          json.containsKey('listContent') ||
          json.containsKey('title'));

  /// Parses one note. [fileName] (without extension) becomes the importRef.
  static ImportCandidate parseNote(
    Map<String, Object?> note,
    String fileName,
    DateTime importTime, {
    Set<String> archiveFiles = const {},
  }) {
    final created =
        parseFlexibleDate(note['createdTimestampUsec']) ??
        parseFlexibleDate(note['userEditedTimestampUsec']);
    final edited = parseFlexibleDate(note['userEditedTimestampUsec']);
    final createdAt = created ?? importTime;

    final text = (note['textContent'] as String?) ?? '';
    final list = note['listContent'];
    final lines = <String>[
      if (text.isNotEmpty) text,
      if (list is List)
        for (final item in list.whereType<Map>())
          '- [${item['isChecked'] == true ? 'x' : ' '}] ${item['text'] ?? ''}',
    ];

    final labels = [
      if (note['labels'] is List)
        for (final l in (note['labels']! as List).whereType<Map>())
          if (l['name'] is String && (l['name']! as String).trim().isNotEmpty)
            (l['name']! as String).trim(),
    ];

    final attachments = note['attachments'] is List
        ? (note['attachments']! as List).whereType<Map>().toList()
        : const <Map>[];
    // Audio/images are imported in a later release (spec P1); count them.
    final skippedAttachments = attachments.length;

    final title = (note['title'] as String?)?.trim();
    return ImportCandidate(
      importRef: fileName,
      source: DreamSource.importKeep,
      dreamDate: localDate(createdAt),
      createdAt: createdAt,
      updatedAt: edited ?? createdAt,
      title: (title == null || title.isEmpty) ? null : title,
      body: lines.join('\n'),
      isFavorite: note['isPinned'] == true,
      tags: labels,
      labels: labels,
      skippedAttachments: skippedAttachments,
      dateFallback: created == null,
      skipReason: note['isTrashed'] == true ? 'In Keep trash' : null,
    );
  }

  /// Parses `(path, bytes)` pairs, keeping only Keep `.json` notes.
  static List<ImportCandidate> parseFiles(
    List<({String path, List<int> bytes})> files,
    DateTime importTime,
  ) {
    final out = <ImportCandidate>[];
    for (final f in files) {
      if (!f.path.toLowerCase().endsWith('.json')) continue;
      Object? json;
      try {
        json = jsonDecode(utf8.decode(f.bytes, allowMalformed: true));
      } on FormatException {
        continue;
      }
      if (!looksLikeKeepNote(json)) continue;
      final name = f.path.split('/').last;
      out.add(
        parseNote(
          (json! as Map).cast<String, Object?>(),
          name.substring(0, name.length - 5),
          importTime,
        ),
      );
    }
    return out;
  }
}
