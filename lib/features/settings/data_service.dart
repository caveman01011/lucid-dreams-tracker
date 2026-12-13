import 'dart:io';

import '../../core/storage/media_paths.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/settings_repository.dart';

/// Storage totals and the "Delete all data" wipe (spec §4.9, §5).
class DataService {
  DataService({required this.db, required this.media, this.databaseFile});

  final AppDatabase db;
  final MediaPaths media;

  /// The SQLite file, when known (null for in-memory test databases).
  final File? databaseFile;

  /// Bytes used by voice notes, attachments and the database.
  Future<int> storageBytes() async {
    var total = 0;
    if (await media.root.exists()) {
      await for (final e in media.root.list(recursive: true)) {
        if (e is File) total += await e.length();
      }
    }
    final dbFile = databaseFile;
    if (dbFile != null && await dbFile.exists()) {
      total += await dbFile.length();
      for (final suffix in ['-wal', '-shm']) {
        final side = File('${dbFile.path}$suffix');
        if (await side.exists()) total += await side.length();
      }
    }
    return total;
  }

  /// Wipes every dream, recording, attachment, tag and import record, and
  /// every media file. Preferences (theme, reminders, onboarding) stay.
  Future<void> deleteAll() async {
    await db.transaction(() async {
      await db.delete(db.dreamTags).go();
      await db.delete(db.recordings).go();
      await db.delete(db.attachments).go();
      await db.delete(db.dreams).go();
      await db.delete(db.tags).go();
      await db.delete(db.importBatches).go();
      await db.delete(db.noRecallCheckins).go();
      await (db.delete(db.appMeta)..where(
            (t) => t.key.isIn([
              SettingsKeys.lastExportAt,
              SettingsKeys.backupNudgeAt,
            ]),
          ))
          .go();
      await db.customStatement('DELETE FROM dreams_fts');
    });
    if (await media.root.exists()) {
      await for (final e in media.root.list()) {
        await e.delete(recursive: true);
      }
    }
  }
}
