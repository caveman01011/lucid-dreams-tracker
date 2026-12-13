import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/media_paths.dart';
import '../data/db/app_database.dart';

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
