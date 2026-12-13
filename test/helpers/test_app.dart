import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:lucidtracker/app/app.dart';
import 'package:lucidtracker/app/providers.dart';
import 'package:lucidtracker/core/storage/media_paths.dart';
import 'package:lucidtracker/data/db/app_database.dart';
import 'package:lucidtracker/features/playback/player_controller.dart';

import 'fakes.dart';

/// Pumps the whole app on an in-memory database and a temp media folder.
Future<AppDatabase> pumpTestApp(
  WidgetTester tester, {
  DateTime Function()? clock,
  DateTime? now,
  FakeRecorder? recorder,
  FakeAudioBackend? audio,
  FakeWidgetHost? widgetHost,
  FakeFileGateway? files,
  FakeNotifications? notifications,
  bool onboarded = true,
}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = AppDatabase(NativeDatabase.memory());
  final dir = Directory.systemTemp.createTempSync('dreams_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        mediaPathsProvider.overrideWithValue(MediaPaths(dir)),
        if (clock != null) clockProvider.overrideWithValue(clock),
        if (now != null) clockProvider.overrideWithValue(() => now),
        recorderFactoryProvider.overrideWithValue(
          () => recorder ?? FakeRecorder(),
        ),
        audioBackendProvider.overrideWithValue(audio ?? FakeAudioBackend()),
        platformIntegrationsProvider.overrideWithValue(false),
        widgetHostProvider.overrideWithValue(widgetHost ?? FakeWidgetHost()),
        fileGatewayProvider.overrideWithValue(files ?? FakeFileGateway()),
        notificationsProvider.overrideWithValue(
          notifications ?? FakeNotifications(),
        ),
        onboardingDoneProvider.overrideWith(() => OnboardingDone(onboarded)),
      ],
      child: const DreamApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

/// Unmounts the app and closes the database inside the test's fake-async
/// zone, so drift's stream-cleanup timers don't count as pending timers.
Future<void> disposeTestApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(Duration.zero);
  await db.close();
}
