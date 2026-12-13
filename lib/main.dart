import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/storage/media_paths.dart';
import 'data/db/app_database.dart';
import 'data/repositories/dream_repository.dart';
import 'features/capture/recording_recovery.dart';
import 'features/playback/player_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Everything is stored locally: SQLite + media files in app-private storage.
  final media = await MediaPaths.onDevice();
  final db = AppDatabase();
  // Trash purge (blueprint §3.5). Runs in the background after first frame.
  final repo = DreamRepository(db, media: media);
  unawaited(repo.purgeExpiredTrash());
  // Recordings interrupted by a crash or kill become dreams (blueprint §5.3).
  unawaited(
    RecordingRecovery(
      media: media,
      repository: repo,
      probeDurationMs: probeAudioDurationMs,
    ).run(),
  );
  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        mediaPathsProvider.overrideWithValue(media),
      ],
      child: const DreamApp(),
    ),
  );
}
