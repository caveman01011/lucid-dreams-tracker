import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';

import 'dreams_format.dart';
import 'import_candidate.dart';
import 'parsers/generic_parser.dart';
import 'parsers/keep_parser.dart';

enum ImportKind { keep, dreamsJson, backupZip, generic, unknown }

/// What a picked file (or files) turned out to be (blueprint §6.1 "detect").
class DetectedImport {
  const DetectedImport({
    required this.kind,
    this.candidates = const [],
    this.genericEntries = const [],
    this.genericKeys = const [],
    this.suggestedMapping,
    this.zipPath,
    this.error,
  });

  final ImportKind kind;
  final List<ImportCandidate> candidates;
  final List<Map<String, Object?>> genericEntries;
  final List<String> genericKeys;
  final FieldMapping? suggestedMapping;

  /// Set for ZIP imports: media files are extracted from here on commit.
  final String? zipPath;
  final String? error;
}

/// Detects and parses import files. Runs in a background isolate so large
/// imports never freeze the UI (spec §4.4.3).
abstract final class ImportDetector {
  static Future<DetectedImport> detectInBackground(
    List<String> paths,
    DateTime importTime,
  ) async {
    final raw = await Isolate.run(() => _encode(detect(paths, importTime)));
    return _decode(raw);
  }

  static DetectedImport detect(List<String> paths, DateTime importTime) {
    try {
      if (paths.length == 1 && paths.single.toLowerCase().endsWith('.zip')) {
        return _detectZip(paths.single, importTime);
      }
      if (paths.length > 1) {
        // Multi-select of Keep's per-note JSON files.
        final files = [
          for (final p in paths)
            (path: p, bytes: File(p).readAsBytesSync() as List<int>),
        ];
        return DetectedImport(
          kind: ImportKind.keep,
          candidates: KeepParser.parseFiles(files, importTime),
        );
      }
      return _detectJson(
        File(paths.single).readAsBytesSync(),
        paths.single,
        importTime,
      );
    } on UnsupportedFormatVersion catch (e) {
      return DetectedImport(kind: ImportKind.unknown, error: e.toString());
    } on ArchiveException {
      return const DetectedImport(
        kind: ImportKind.unknown,
        error: 'This ZIP file can’t be read.',
      );
    } on FormatException {
      return const DetectedImport(
        kind: ImportKind.unknown,
        error: 'This file isn’t valid JSON.',
      );
    }
  }

  static DetectedImport _detectJson(
    List<int> bytes,
    String path,
    DateTime importTime,
  ) {
    final json = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    if (DreamsFormat.looksLikeDreamsFile(json)) {
      return DetectedImport(
        kind: ImportKind.dreamsJson,
        candidates: DreamsFormat.parse(
          (json as Map).cast<String, Object?>(),
          importTime,
        ),
      );
    }
    if (KeepParser.looksLikeKeepNote(json)) {
      return DetectedImport(
        kind: ImportKind.keep,
        candidates: KeepParser.parseFiles([
          (path: path, bytes: bytes),
        ], importTime),
      );
    }
    final entries = GenericParser.findEntries(json);
    if (entries == null) {
      return const DetectedImport(
        kind: ImportKind.unknown,
        error: 'No list of entries was found in this file.',
      );
    }
    // An array of Keep notes (some tools merge them).
    if (entries.isNotEmpty && entries.every(KeepParser.looksLikeKeepNote)) {
      return DetectedImport(
        kind: ImportKind.keep,
        candidates: [
          for (final (i, e) in entries.indexed)
            KeepParser.parseNote(e, 'note-$i', importTime),
        ],
      );
    }
    final keys = GenericParser.keysOf(entries);
    return DetectedImport(
      kind: ImportKind.generic,
      genericEntries: entries,
      genericKeys: keys,
      suggestedMapping: GenericParser.suggest(keys),
    );
  }

  static DetectedImport _detectZip(String path, DateTime importTime) {
    final input = InputFileStream(path);
    try {
      final archive = ZipDecoder().decodeStream(input);
      final names = {
        for (final f in archive.files)
          if (f.isFile) f.name,
      };

      ArchiveFile? dreamsJson;
      for (final f in archive.files) {
        if (f.isFile &&
            (f.name == 'dreams.json' || f.name.endsWith('/dreams.json'))) {
          dreamsJson = f;
          break;
        }
      }
      if (dreamsJson != null) {
        final prefix = dreamsJson.name.substring(
          0,
          dreamsJson.name.length - 'dreams.json'.length,
        );
        final json = jsonDecode(utf8.decode(dreamsJson.readBytes()!));
        if (DreamsFormat.looksLikeDreamsFile(json)) {
          final relNames = {
            for (final n in names)
              if (n.startsWith(prefix)) n.substring(prefix.length),
          };
          final candidates = DreamsFormat.parse(
            (json as Map).cast<String, Object?>(),
            importTime,
            archiveFiles: relNames,
            fromZip: true,
          );
          return DetectedImport(
            kind: ImportKind.backupZip,
            zipPath: path,
            candidates: [
              for (final c in candidates) _prefixArchivePaths(c, prefix),
            ],
          );
        }
      }

      final keepFiles = [
        for (final f in archive.files)
          if (f.isFile &&
              f.name.toLowerCase().endsWith('.json') &&
              f.name.contains('Keep/'))
            (path: f.name, bytes: f.readBytes()! as List<int>),
      ];
      if (keepFiles.isNotEmpty) {
        return DetectedImport(
          kind: ImportKind.keep,
          candidates: KeepParser.parseFiles(keepFiles, importTime),
        );
      }
      return const DetectedImport(
        kind: ImportKind.unknown,
        error: 'This ZIP has neither a dreams backup nor Google Keep notes.',
      );
    } finally {
      input.closeSync();
    }
  }

  static ImportCandidate _prefixArchivePaths(ImportCandidate c, String prefix) {
    if (prefix.isEmpty) return c;
    final m = c.toMap();
    m['recordings'] = [
      for (final r in c.recordings)
        {
          ...r.toMap(),
          'archivePath': r.archivePath == null
              ? null
              : '$prefix${r.archivePath}',
        },
    ];
    return ImportCandidate.fromMap(m);
  }

  // Isolate messages are plain maps.
  static Map<String, Object?> _encode(DetectedImport d) => {
    'kind': d.kind.name,
    'candidates': [for (final c in d.candidates) c.toMap()],
    'genericEntries': d.genericEntries,
    'genericKeys': d.genericKeys,
    'suggestedMapping': d.suggestedMapping?.toMap(),
    'zipPath': d.zipPath,
    'error': d.error,
  };

  static DetectedImport _decode(Map<String, Object?> m) => DetectedImport(
    kind: ImportKind.values.byName(m['kind']! as String),
    candidates: [
      for (final c in m['candidates']! as List)
        ImportCandidate.fromMap((c as Map).cast<String, Object?>()),
    ],
    genericEntries: [
      for (final e in m['genericEntries']! as List)
        (e as Map).cast<String, Object?>(),
    ],
    genericKeys: (m['genericKeys']! as List).cast<String>(),
    suggestedMapping: m['suggestedMapping'] == null
        ? null
        : FieldMapping.fromMap(
            (m['suggestedMapping']! as Map).cast<String, Object?>(),
          ),
    zipPath: m['zipPath'] as String?,
    error: m['error'] as String?,
  );
}
