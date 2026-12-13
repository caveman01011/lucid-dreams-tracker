import '../db/app_database.dart';

/// Reads and writes small settings in the local `app_meta` table.
class SettingsRepository {
  SettingsRepository(this._db);
  final AppDatabase _db;

  Future<String?> read(String key) async {
    final row = await (_db.select(
      _db.appMeta,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Stream<String?> watch(String key) => (_db.select(
    _db.appMeta,
  )..where((t) => t.key.equals(key))).watchSingleOrNull().map((r) => r?.value);

  Future<void> write(String key, String value) => _db
      .into(_db.appMeta)
      .insertOnConflictUpdate(AppMetaCompanion.insert(key: key, value: value));
}

abstract final class SettingsKeys {
  static const theme = 'theme';
  static const audioQuality = 'audio_quality';
  static const lastExportAt = 'last_export_at';
  static const reminderEnabled = 'reminder_enabled';
  static const reminderTime = 'reminder_time'; // "07:30"
  static const onboardingDone = 'onboarding_done';
  static const startScreen = 'start_screen'; // journal | record | write
  static const emberAtWake = 'ember_at_wake';
  static const backupNudgeAt = 'backup_nudge_at';
}
