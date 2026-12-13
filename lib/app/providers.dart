import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/media_paths.dart';
import '../data/db/app_database.dart';
import '../data/repositories/dream_repository.dart';
import '../features/capture/recorder_service.dart';
import '../data/repositories/settings_repository.dart';
import '../features/import_export/export_service.dart';
import '../features/import_export/file_gateway.dart';
import '../features/import_export/import_service.dart';
import '../features/reminders/notifications.dart';
import '../features/settings/data_service.dart';
import '../features/reminders/reminder_service.dart';
import '../features/widget_bridge/widget_bridge.dart';

/// Overridden in `main()` (and in tests with an in-memory database).
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

/// Overridden in `main()` (and in tests with a temp directory).
final mediaPathsProvider = Provider<MediaPaths>(
  (ref) => throw UnimplementedError('mediaPathsProvider must be overridden'),
);

/// Injectable clock so date logic is testable.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final dreamRepositoryProvider = Provider<DreamRepository>(
  (ref) => DreamRepository(
    ref.watch(databaseProvider),
    media: ref.watch(mediaPathsProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Creates a recorder per capture session.
final recorderFactoryProvider = Provider<RecorderService Function()>(
  (ref) => RecordRecorderService.new,
);

final foregroundServiceProvider = Provider<RecordingForegroundService>(
  (ref) => RecordingForegroundService(),
);

final widgetHostProvider = Provider<WidgetHost>((ref) => HomeWidgetHost());

/// Home-screen widget, shortcuts and other platform hooks. Off in widget
/// tests.
final platformIntegrationsProvider = Provider<bool>((ref) => true);

final fileGatewayProvider = Provider<FileGateway>(
  (ref) => PlatformFileGateway(ref.watch(mediaPathsProvider)),
);

final importServiceProvider = Provider<ImportService>(
  (ref) => ImportService(
    db: ref.watch(databaseProvider),
    repository: ref.watch(dreamRepositoryProvider),
    media: ref.watch(mediaPathsProvider),
    clock: ref.watch(clockProvider),
  ),
);

final exportServiceProvider = Provider<ExportService>(
  (ref) => ExportService(
    repository: ref.watch(dreamRepositoryProvider),
    media: ref.watch(mediaPathsProvider),
    settings: SettingsRepository(ref.watch(databaseProvider)),
    clock: ref.watch(clockProvider),
  ),
);

final notificationsProvider = Provider<NotificationsPort>(
  (ref) => LocalNotifications(),
);

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(
    notifications: ref.watch(notificationsProvider),
    settings: SettingsRepository(ref.watch(databaseProvider)),
    repository: ref.watch(dreamRepositoryProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Whether onboarding was completed. Read before the first frame in
/// `main()` so the router can decide where to start.
final onboardingDoneProvider = NotifierProvider<OnboardingDone, bool>(
  OnboardingDone.new,
);

class OnboardingDone extends Notifier<bool> {
  OnboardingDone([this._initial = true]);
  final bool _initial;

  @override
  bool build() => _initial;

  Future<void> complete() async {
    state = true;
    await SettingsRepository(ref.read(databaseProvider))
        .write(SettingsKeys.onboardingDone, 'true');
  }
}

final dataServiceProvider = Provider<DataService>((ref) {
  final media = ref.watch(mediaPathsProvider);
  return DataService(
    db: ref.watch(databaseProvider),
    media: media,
    // <AppSupport>/db/dreams.sqlite, next to <AppSupport>/media.
    databaseFile: File(p.join(media.root.parent.path, 'db', 'dreams.sqlite')),
  );
});
