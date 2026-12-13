import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/enums.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Dreams,
    Recordings,
    Attachments,
    Tags,
    DreamTags,
    ImportBatches,
    NoRecallCheckins,
    AppMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openOnDevice());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_dreams_date ON dreams (dream_date DESC) '
        'WHERE deleted_at IS NULL',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_dreams_import ON dreams (source, import_ref)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_recordings_dream ON recordings (dream_id, sort_index)',
      );
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Local storage only: the database lives in the app-private Application
  /// Support directory. There is no cloud database (spec §1, principle 3).
  static QueryExecutor _openOnDevice() => driftDatabase(
    name: 'dreams',
    native: DriftNativeOptions(
      databasePath: () async {
        final support = await getApplicationSupportDirectory();
        final dir = Directory(p.join(support.path, 'db'));
        await dir.create(recursive: true);
        return p.join(dir.path, 'dreams.sqlite');
      },
    ),
  );
}
