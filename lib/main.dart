import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/storage/media_paths.dart';
import 'data/db/app_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Everything is stored locally: SQLite + media files in app-private storage.
  final media = await MediaPaths.onDevice();
  final db = AppDatabase();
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
