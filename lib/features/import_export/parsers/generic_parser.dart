import '../../../models/enums.dart';
import '../import_candidate.dart';
import 'dates.dart';

/// Which keys of a generic JSON entry map to which dream fields
/// (spec §4.4.2). Only [body] is required.
class FieldMapping {
  const FieldMapping({required this.body, this.title, this.date, this.tags});

  final String body;
  final String? title;
  final String? date;
  final String? tags;

  Map<String, String?> toMap() => {
    'body': body,
    'title': title,
    'date': date,
    'tags': tags,
  };

  static FieldMapping fromMap(Map<String, Object?> m) => FieldMapping(
    body: m['body']! as String,
    title: m['title'] as String?,
    date: m['date'] as String?,
    tags: m['tags'] as String?,
  );
}

abstract final class GenericParser {
  /// The array of entries: a top-level array, or the first array property
  /// holding objects (`notes`, `entries`, `items`, …).
  static List<Map<String, Object?>>? findEntries(Object? json) {
    List<Map<String, Object?>>? objects(Object? v) {
      if (v is! List) return null;
      final maps = v.whereType<Map>().toList();
      if (maps.isEmpty) return null;
      return [for (final m in maps) m.cast<String, Object?>()];
    }

    final top = objects(json);
    if (top != null) return top;
    if (json is Map) {
      for (final key in const ['notes', 'entries', 'items', 'dreams']) {
        final found = objects(json[key]);
        if (found != null) return found;
      }
      for (final v in json.values) {
        final found = objects(v);
        if (found != null) return found;
      }
    }
    return null;
  }

  /// Keys seen in the first 20 entries, most common first.
  static List<String> keysOf(List<Map<String, Object?>> entries) {
    final counts = <String, int>{};
    for (final e in entries.take(20)) {
      for (final k in e.keys) {
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    return counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  }

  static String? _pick(List<String> keys, List<String> names) {
    final lower = {for (final k in keys) k.toLowerCase(): k};
    for (final n in names) {
      final k = lower[n.toLowerCase()];
      if (k != null) return k;
    }
    return null;
  }

  /// Guesses a mapping from common key names. Null if no body key fits.
  static FieldMapping? suggest(List<String> keys) {
    final body = _pick(keys, const [
      'content',
      'text',
      'body',
      'note',
      'textContent',
      'description',
      'entry',
    ]);
    if (body == null) return null;
    return FieldMapping(
      body: body,
      title: _pick(keys, const ['title', 'name', 'subject']),
      date: _pick(keys, const [
        'date',
        'created',
        'createdAt',
        'created_at',
        'timestamp',
        'createdTimestampUsec',
      ]),
      tags: _pick(keys, const ['tags', 'labels', 'categories']),
    );
  }

  static List<ImportCandidate> parse(
    List<Map<String, Object?>> entries,
    FieldMapping mapping,
    DateTime importTime,
  ) {
    final out = <ImportCandidate>[];
    for (final (i, e) in entries.indexed) {
      final body = _text(e[mapping.body]);
      final title = mapping.title == null ? null : _text(e[mapping.title]);
      final date = mapping.date == null
          ? null
          : parseFlexibleDate(e[mapping.date]);
      final created = date ?? importTime;
      final ref = e['id'] ?? e['uuid'] ?? e['_id'];
      out.add(
        ImportCandidate(
          importRef: ref != null ? '$ref' : '#$i',
          source: DreamSource.importJson,
          dreamDate: localDate(created),
          createdAt: created,
          updatedAt: created,
          title: (title == null || title.trim().isEmpty) ? null : title.trim(),
          body: body,
          tags: mapping.tags == null ? const [] : _tags(e[mapping.tags]),
          dateFallback: mapping.date != null && date == null,
        ),
      );
    }
    return out;
  }

  static String _text(Object? v) => switch (v) {
    null => '',
    String s => s,
    List l => l.map(_text).where((s) => s.isNotEmpty).join('\n'),
    Map m => (m['text'] ?? m['name'] ?? '').toString(),
    _ => v.toString(),
  };

  static List<String> _tags(Object? v) => switch (v) {
    String s => s.split(RegExp(r'[,;#]')).map((t) => t.trim()).toList(),
    List l => [for (final x in l) _text(x).trim()],
    _ => const [],
  }..removeWhere((t) => t.isEmpty);
}
