import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../core/storage/media_paths.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/dream_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../models/dream_entry.dart';
import 'dreams_format.dart';

/// File names for downloads (spec §4.5.2): `dream_YYYY-MM-DD_HHMM_<n>.m4a`,
/// from the recording's local start time and its position in the dream.
abstract final class FileNamer {
  static String voiceNote(Recording r) {
    final t = r.createdAt.toLocal();
    return 'dream_${DateFormat('yyyy-MM-dd_HHmm').format(t)}_${r.sortIndex + 1}.m4a';
  }

  static String dreamsJson(DateTime now) =>
      'dreams_${DateFormat('yyyy-MM-dd').format(now)}.json';

  static String backupZip(DateTime now) =>
      'dreams-backup_${DateFormat('yyyy-MM-dd').format(now)}.zip';

  static String allVoiceNotesZip(DateTime now) =>
      'dream-voice-notes_${DateFormat('yyyy-MM-dd').format(now)}.zip';

  static String singleDreamJson(DreamEntry e) {
    final date = DateFormat('yyyy-MM-dd').format(e.dream.dreamDate);
    final slug = slugify(e.dream.title ?? e.dream.body.split('\n').first);
    return slug.isEmpty ? 'dream_$date.json' : 'dream_${date}_$slug.json';
  }

  static String dreamVoiceNotesZip(DreamEntry e) =>
      'dream_${DateFormat('yyyy-MM-dd').format(e.dream.dreamDate)}_voice-notes.zip';

  /// Lowercase ASCII words joined by dashes, at most 40 chars; safe on
  /// Windows, macOS and Android file systems.
  static String slugify(String input) {
    final s = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return s.length > 40
        ? s.substring(0, 40).replaceAll(RegExp(r'-+$'), '')
        : s;
  }
}

/// A file ready to be saved or shared, in `media/tmp/export/`.
class ExportFile {
  const ExportFile(this.path, this.fileName, this.mimeType);
  final String path;
  final String fileName;
  final String mimeType;
}

/// Builds export files (spec §4.5, blueprint §6.5–6.6). Heavy work runs in
/// a background isolate; ZIPs stream to disk instead of memory.
class ExportService {
  ExportService({
    required this.repository,
    required this.media,
    required this.settings,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final DreamRepository repository;
  final MediaPaths media;
  final SettingsRepository settings;
  final DateTime Function() _now;

  Directory get _exportDir => Directory(p.join(media.tmp.path, 'export'));

  static String _date(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// One dream as a plain map in the Dreams JSON schema.
  Map<String, Object?> dreamToJson(DreamEntry e, {required bool withAudio}) {
    final d = e.dream;
    return {
      'id': d.id,
      'dreamDate': _date(d.dreamDate),
      'createdAt': d.createdAt.toUtc().toIso8601String(),
      'updatedAt': d.updatedAt.toUtc().toIso8601String(),
      'title': d.title,
      'body': d.body,
      'isLucid': d.isLucid,
      'lucidity': d.lucidity,
      'vividness': d.vividness,
      'mood': d.mood?.name,
      'isNightmare': d.isNightmare,
      'isRecurring': d.isRecurring,
      'isFavorite': d.isFavorite,
      'tags': e.tags,
      'dreamSigns': const <String>[],
      'recordings': [
        for (final r in e.recordings)
          {
            'id': r.id,
            'file': r.relativePath == null ? null : 'media/${r.relativePath}',
            'fileName': FileNamer.voiceNote(r),
            'mimeType': 'audio/mp4',
            'durationMs': r.durationMs,
            'sizeBytes': r.sizeBytes,
            'createdAt': r.createdAt.toUtc().toIso8601String(),
            'included': withAudio && r.relativePath != null,
            'transcript': r.transcript,
          },
      ],
      'attachments': const <Object>[],
    };
  }

  Future<List<DreamEntry>> _all() => repository.watchJournal().first;

  Future<File> _fresh(String name) async {
    await _exportDir.create(recursive: true);
    final f = File(p.join(_exportDir.path, name));
    if (await f.exists()) await f.delete();
    return f;
  }

  /// Dreams JSON for [entries] (all dreams if null).
  Future<ExportFile> exportJson([List<DreamEntry>? entries]) async {
    final list = entries ?? await _all();
    final name = entries != null && entries.length == 1
        ? FileNamer.singleDreamJson(entries.single)
        : FileNamer.dreamsJson(_now());
    final data = DreamsFormat.wrap([
      for (final e in list) dreamToJson(e, withAudio: false),
    ], _now());
    final path = (await _fresh(name)).path;
    await _writeJsonInBackground(path, data);
    return ExportFile(path, name, 'application/json');
  }

  /// Full backup: `dreams.json` + every voice note under `media/…`.
  Future<ExportFile> exportBackupZip() async {
    final list = await _all();
    final data = DreamsFormat.wrap([
      for (final e in list) dreamToJson(e, withAudio: true),
    ], _now());
    final json = const JsonEncoder.withIndent('  ').convert(data);
    final files = <(String, String)>[
      for (final e in list)
        for (final r in e.recordings)
          if (r.relativePath != null)
            (media.resolve(r.relativePath!), 'media/${r.relativePath}'),
    ];
    final name = FileNamer.backupZip(_now());
    final out = (await _fresh(name)).path;
    await _zipInBackground(out, files, {'dreams.json': json});
    return ExportFile(out, name, 'application/zip');
  }

  /// Every voice note (or those of [entries]) as `YYYY/MM/<name>.m4a` plus
  /// an `index.json` mapping files to dreams.
  Future<ExportFile> exportVoiceNotesZip([List<DreamEntry>? entries]) async {
    final list = entries ?? await _all();
    final files = <(String, String)>[];
    final index = <Map<String, Object?>>[];
    for (final e in list) {
      for (final r in e.recordings) {
        if (r.relativePath == null) continue;
        final t = r.createdAt.toLocal();
        final inZip = entries != null && entries.length == 1
            ? FileNamer.voiceNote(r)
            : '${t.year}/${t.month.toString().padLeft(2, '0')}/${FileNamer.voiceNote(r)}';
        files.add((media.resolve(r.relativePath!), inZip));
        index.add({
          'file': inZip,
          'dreamId': e.id,
          'dreamDate': _date(e.dream.dreamDate),
          'title': e.dream.title,
          'durationMs': r.durationMs,
        });
      }
    }
    final name = entries != null && entries.length == 1
        ? FileNamer.dreamVoiceNotesZip(entries.single)
        : FileNamer.allVoiceNotesZip(_now());
    final out = (await _fresh(name)).path;
    final indexJson = const JsonEncoder.withIndent('  ').convert(index);
    await _zipInBackground(out, files, {'index.json': indexJson});
    return ExportFile(out, name, 'application/zip');
  }

  /// The original `.m4a`, copied (no re-encoding) under its download name.
  Future<ExportFile> exportVoiceNote(Recording r) async {
    final name = FileNamer.voiceNote(r);
    final dest = await _fresh(name);
    await File(media.resolve(r.relativePath!)).copy(dest.path);
    return ExportFile(dest.path, name, 'audio/mp4');
  }

  /// Voice notes of one dream: one file directly, several as a ZIP.
  Future<ExportFile?> exportDreamVoiceNotes(DreamEntry e) async {
    final recs = e.recordings.where((r) => r.relativePath != null).toList();
    if (recs.isEmpty) return null;
    if (recs.length == 1) return exportVoiceNote(recs.single);
    return exportVoiceNotesZip([e]);
  }

  Future<void> markExported() =>
      settings.write(SettingsKeys.lastExportAt, _now().toIso8601String());

  Future<void> cleanUp() async {
    if (await _exportDir.exists()) await _exportDir.delete(recursive: true);
  }

  // Static so isolate closures capture only their arguments.
  static Future<void> _writeJsonInBackground(
    String path,
    Map<String, Object?> data,
  ) => Isolate.run(
    () => File(path)
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(data)),
  );

  static Future<void> _zipInBackground(
    String out,
    List<(String, String)> files,
    Map<String, String> texts,
  ) => Isolate.run(() => _zip(out, files, texts));

  static void _zip(
    String out,
    List<(String, String)> files,
    Map<String, String> texts,
  ) {
    final encoder = ZipFileEncoder()..create(out);
    for (final t in texts.entries) {
      final bytes = utf8.encode(t.value);
      encoder.addArchiveFile(ArchiveFile.bytes(t.key, bytes));
    }
    for (final (src, name) in files) {
      final f = File(src);
      if (!f.existsSync()) continue;
      // .m4a is already compressed: store it.
      encoder.addFileSync(f, name, 0);
    }
    encoder.closeSync();
  }
}
