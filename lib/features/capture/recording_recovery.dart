import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/storage/media_paths.dart';
import '../../data/repositories/dream_repository.dart';

/// Recovers recordings interrupted by a crash or kill (blueprint §5.3).
///
/// Any `.m4a` left in `media/tmp/` bigger than ~4 KB becomes a voice note on
/// a new "Recovered voice note" dream. A recording is never lost.
class RecordingRecovery {
  RecordingRecovery({
    required this.media,
    required this.repository,
    required this.probeDurationMs,
  });

  final MediaPaths media;
  final DreamRepository repository;

  /// Reads the duration of an audio file, or null if it can't be read.
  final Future<int?> Function(String path) probeDurationMs;

  static const minBytes = 4 * 1024;

  /// Returns the ids of dreams created for recovered recordings.
  Future<List<String>> run() async {
    final tmp = media.tmp;
    if (!await tmp.exists()) return const [];
    final created = <String>[];
    await for (final entity in tmp.list()) {
      if (entity is! File || p.extension(entity.path) != '.m4a') continue;
      final size = await entity.length();
      if (size < minBytes) {
        await entity.delete();
        continue;
      }
      final id = p.basenameWithoutExtension(entity.path);
      final modified = await entity.lastModified();
      final rel = MediaPaths.newRecordingPath(modified, id: id);
      final dest = File(media.resolve(rel));
      await dest.parent.create(recursive: true);
      await entity.rename(dest.path);
      final duration = await probeDurationMs(dest.path);
      created.add(
        await repository.addRecording(
          recordingId: id,
          relativePath: rel,
          durationMs: duration ?? 0,
          sizeBytes: size,
          createdAt: modified,
          title: 'Recovered voice note',
        ),
      );
    }
    return created;
  }
}
