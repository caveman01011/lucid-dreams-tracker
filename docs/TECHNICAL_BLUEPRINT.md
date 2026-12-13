# Lucid Dreams Tracker — Technical Blueprint (Flutter)

Status: Draft v0.1 · Last updated: 2026-12-13
Companion docs: [Product spec](SPEC.md) · [Design system](DESIGN_SYSTEM.md)

This document explains how the product in [SPEC.md](SPEC.md) is built, stored, tested and shipped. Visual decisions (colors, type, components, widget visuals) live in [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) and are consumed here as a `ThemeData` + design tokens.

> **Storage rule: local only, no cloud database.** Every piece of app data (the SQLite database, voice recordings, sketches, photos, settings and widget state) lives in the device's local storage. There is no backend, no cloud database (no Firebase, Supabase or similar), no account, and no sync service. The app makes no network calls, and release builds ship without the `INTERNET` permission. The only way data leaves the device is when the user explicitly exports a backup file (§6.3) or relies on the OS's own device backup. Any future proposal to add cloud storage must change this rule in SPEC.md first.

> **Package versions** below were checked in December 2026. Re-check pub.dev when scaffolding and pin with caret ranges.

---

## 1. Stack summary

| Concern | Choice | Why |
|---|---|---|
| Framework | Flutter (stable channel), Dart 3 | One codebase for Android + iOS; native widget extensions written alongside. |
| Targets | Android minSdk 26, targetSdk = latest required by Play; iOS 16.0+ | iOS 16 covers interactive-enough WidgetKit + lock-screen widgets; API 26 covers ~97% of Android. |
| State management | `flutter_riverpod` (+ `riverpod_annotation` / generator) | Testable, no BuildContext coupling, good async support. |
| Navigation | `go_router` | Declarative routes that double as deep links from the widget and notifications. |
| Database | `drift` + `drift_flutter` (SQLite) | Relational data, migrations, FTS5 full-text search, reactive streams, type-safe queries. |
| Audio recording | `record` (v7.x) | AAC-LC/.m4a encoding on both platforms, pause/resume, amplitude stream for the level meter. |
| Audio playback | `just_audio` (+ `audio_session`) | Reliable seek, speed control, audio focus handling. |
| Home-screen widget | `home_widget` (v0.9.x) + native code: Kotlin (Jetpack Glance) on Android, Swift (WidgetKit) on iOS | Flutter cannot render home-screen widgets; `home_widget` bridges shared data and click URIs. |
| Notifications | `flutter_local_notifications` + `timezone` + `flutter_timezone` | Local daily reminders with actions. |
| File picking | `file_picker` | Pick `.json` / `.zip` for import. |
| ZIP | `archive` | Read Google Takeout ZIPs, write full backups. |
| Sharing / export | `share_plus` | OS share sheet / Save to Files. |
| Paths | `path_provider`, `path` | App-private storage locations. |
| Permissions | `permission_handler` | Mic + notification permission UX. |
| App shortcuts | `quick_actions` | Long-press app icon → Record / Write. |
| IDs | `uuid` | Stable ids for dreams, recordings, import batches. |
| Immutable models | `freezed` + `json_serializable` | Value types and JSON (de)serialization for import/export. |
| Biometric lock (P1) | `local_auth` | App lock. |
| Sketching (P1) | Custom `CustomPainter` canvas (no package) | Simple pen/eraser/undo; exported to PNG via `PictureRecorder`. |
| Lints | `flutter_lints` or `very_good_analysis` | Consistent code. |
| Tests | `flutter_test`, `mocktail`, `integration_test` | Unit, widget and on-device tests. |

---

## 2. Architecture

Feature-first folders with a thin layered split inside each feature: **presentation → application (controllers/services) → data (repositories, DAOs, platform adapters)**. Domain models are plain immutable classes shared across features.

```
lib/
  main.dart                     # bootstrap: ProviderScope, DB open, deep-link + widget init
  app/
    app.dart                    # MaterialApp.router, theme from design tokens
    router.dart                 # go_router routes (also deep-link targets)
    deep_links.dart             # maps widget/notification/shortcut URIs → routes
  core/
    theme/                      # tokens.dart, theme.dart (generated from DESIGN_SYSTEM.md)
    storage/media_paths.dart    # resolves relative media paths ↔ absolute
    utils/                      # dates (dreamDate, streak math), result types, logging
  data/
    db/
      app_database.dart         # drift database, migrations
      tables.dart               # Dreams, Recordings, Attachments, Tags, DreamTags, ImportBatches
      daos/                     # dreams_dao.dart, recordings_dao.dart, search_dao.dart
    repositories/
      dream_repository.dart
      media_repository.dart     # file create/move/delete, orphan cleanup
  features/
    capture/                    # record + write screens, RecorderController
    journal/                    # list, search, filters, detail, calendar (P1)
    playback/                   # PlayerController (single active player)
    import_export/              # parsers (keep, backup, generic), mapper UI, exporter
    widget_bridge/              # pushes state to home_widget, handles widget clicks
    reminders/                  # notification scheduling
    settings/
    onboarding/
  models/                       # Dream, Recording, Attachment, Mood, ImportSource (freezed)
android/
  app/src/main/kotlin/.../widget/   # Glance widget + receiver
ios/
  DreamWidget/                      # WidgetKit extension (Swift)
test/ integration_test/
```

**Rules**

- UI never touches drift or the file system directly; it goes through repositories exposed as Riverpod providers.
- All media paths stored in the DB are **relative** to the media root (`recordings/2026/12/<uuid>.m4a`). `MediaPaths` resolves them at runtime, because the iOS app-container path changes between installs/updates.
- Long work (import parsing, backup zipping) runs in a background isolate via `Isolate.run`, so the UI never freezes (spec §4.4.3).

---

## 3. Data layer

### 3.1 Tables (drift)

```dart
class Dreams extends Table {
  TextColumn get id => text()();                       // uuid
  DateTimeColumn get dreamDate => dateTime()();         // stored as local date at 00:00
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get title => text().nullable()();
  TextColumn get body => text().withDefault(const Constant(''))();
  BoolColumn get isLucid => boolean().withDefault(const Constant(false))();
  IntColumn get lucidity => integer().nullable()();     // 0..5
  IntColumn get vividness => integer().nullable()();    // 1..5
  IntColumn get mood => intEnum<Mood>().nullable()();
  BoolColumn get isNightmare => boolean().withDefault(const Constant(false))();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  TextColumn get source => textEnum<DreamSource>()();
  TextColumn get importRef => text().nullable()();
  TextColumn get importBatchId => text().nullable().references(ImportBatches, #id)();
  DateTimeColumn get deletedAt => dateTime().nullable()();   // soft delete (trash, 30 days)
  @override Set<Column> get primaryKey => {id};
}

class Recordings extends Table {
  TextColumn get id => text()();
  TextColumn get dreamId => text().references(Dreams, #id, onDelete: KeyAction.cascade)();
  TextColumn get relativePath => text()();
  IntColumn get durationMs => integer()();
  IntColumn get sizeBytes => integer()();
  IntColumn get sortIndex => integer()();
  TextColumn get transcript => text().nullable()();          // P1
  DateTimeColumn get createdAt => dateTime()();
  @override Set<Column> get primaryKey => {id};
}

class Attachments extends Table { /* id, dreamId, kind (sketch|photo), relativePath, sortIndex, createdAt */ }
class Tags extends Table       { /* id, name (unique, lowercase normalized), kind (tag|dreamSign) */ }
class DreamTags extends Table  { /* dreamId, tagId — composite PK */ }
class ImportBatches extends Table { /* id, source, createdAt, itemCount, undoneAt */ }
class NoRecallCheckins extends Table { /* date PK, createdAt — P1, spec §3.4 */ }
```

Indexes: `Dreams(dreamDate DESC) WHERE deletedAt IS NULL`, `Dreams(source, importRef)`, `Recordings(dreamId, sortIndex)`.

### 3.2 Full-text search

A drift-managed FTS5 virtual table `dreams_fts(title, body, tags, transcripts)` with `content=''` kept in sync by triggers on `Dreams`, `DreamTags` and `Recordings.transcript`. Queries use prefix matching (`term*`) so results appear as the user types. Target: < 200 ms on 5,000 dreams (spec §5).

### 3.3 Streak computation

Computed in SQL from distinct `dreamDate` values (plus `NoRecallCheckins` in P1) where `deletedAt IS NULL`, walked backwards from today in Dart. Rules from spec §3.4: imported rows (`source != app`) count only if `dreamDate >= yesterday`. Longest streak is persisted in a small `AppMeta` key/value table and only increased.

### 3.4 Migrations

`schemaVersion` starts at 1. Every schema change adds a step in `MigrationStrategy.onUpgrade` and a generated schema snapshot (`drift_dev schema dump`) so migrations are tested with `drift_dev`'s schema verifier in CI.

### 3.5 Trash purge

On app start (and at most once a day), delete dreams with `deletedAt < now - 30 days`, then delete their media files. A separate orphan sweep removes files under the media root that no DB row references (protects against crashes between DB delete and file delete).

---

## 4. File storage layout

```
<ApplicationSupportDirectory>/              # not user-visible, backed up by OS backup
  db/dreams.sqlite
  media/
    recordings/YYYY/MM/<uuid>.m4a
    attachments/YYYY/MM/<uuid>.png|.jpg     # P1
    tmp/                                    # in-progress recordings
```

- Android: `getApplicationSupportDirectory()` → `/data/data/<pkg>/files`. Included in Android Auto Backup by default; we keep it (≤ 25 MB limit means media may be skipped; that's acceptable, our ZIP backup is the real backup).
- iOS: `Library/Application Support`, included in iCloud device backup.
- Writing a recording: record into `media/tmp/<uuid>.m4a`; on stop, `File.rename` into its final dated folder, then insert the DB row in the same logical step. If the app dies mid-recording, the temp file is recovered on next launch (§5.3).

---

## 5. Voice recording

### 5.1 Format decision (MP3 vs AAC)

The brief asked for "a small MP3 file". Neither Android's `MediaRecorder` nor iOS's `AVAudioRecorder` can encode MP3, and adding an MP3 encoder (LAME via FFI) costs app size and licensing review for no user-visible gain. We record **AAC-LC in an `.m4a` container**:

| Setting | Standard (default) | High |
|---|---|---|
| Encoder | `AudioEncoder.aacLc` | `AudioEncoder.aacLc` |
| Channels | 1 (mono) | 1 |
| Sample rate | 32,000 Hz | 44,100 Hz |
| Bit rate | 64,000 bps | 128,000 bps |
| Size | ~0.48 MB/min | ~0.96 MB/min |

AAC at 64 kbps mono sounds better than MP3 at the same rate, plays on every phone, computer and browser, and is what voice memo apps use. Should a real MP3 be needed for export, see §5.4.

### 5.2 Recorder controller

```dart
final recorder = AudioRecorder();             // package:record
await recorder.start(
  const RecordConfig(
    encoder: AudioEncoder.aacLc,
    numChannels: 1,
    sampleRate: 32000,
    bitRate: 64000,
    autoGain: true,
    noiseSuppress: true,
    echoCancel: false,
  ),
  path: tmpPath,
);
recorder.onAmplitudeChanged(const Duration(milliseconds: 80)) // → level meter
recorder.pause(); recorder.resume(); final path = await recorder.stop();
```

`RecorderController` (Riverpod `Notifier`) owns states `idle → starting → recording ⇄ paused → saving → saved | discarded | error`, the elapsed timer, the 14:00 warning and the 15:00 auto-stop, and the < 1 s discard rule (spec §3.2).

**Audio session.** Configure with `audio_session`: iOS category `playAndRecord`, mode `spokenAudio`, options `defaultToSpeaker` + `allowBluetooth`. On interruption (call, Siri, another app), call `stop()` and save what exists (spec: never lose a recording).

**Background recording.**
- iOS: `UIBackgroundModes` → `audio` in `Info.plist`, and `NSMicrophoneUsageDescription`. Recording continues when locked; the system shows the mic indicator.
- Android: `RECORD_AUDIO` permission, and a foreground service of type `microphone` (`FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MICROPHONE` permissions, Android 14+ requirement) with an ongoing "Recording dream…" notification and a Stop action. `record` handles the recorder; a small Kotlin service (or `flutter_foreground_task`) keeps the process alive. Start the service while the app is in the foreground (Android 14 forbids starting microphone FGS from background).

### 5.3 Crash recovery

On launch, any file left in `media/tmp/` larger than ~4 KB is treated as an interrupted recording: AAC-in-M4A written by Android `MediaRecorder` may lack a finalized `moov` atom if the process was killed. Strategy:
1. Try opening it with `just_audio` to read duration.
2. If unreadable, keep the file anyway, attach it to a "Recovered dream" with a warning badge, and log it. P1: re-record in **ADTS `.aac`** (`AudioEncoder.aacLc` with `.aac` path on Android), which is a streamable format that stays playable even if never finalized; evaluate during the recorder spike.

### 5.4 Optional MP3 export (P2)

If users ask for MP3 specifically, add MP3 *on export only* by transcoding with a LAME-based FFI plugin in a background isolate. `ffmpeg_kit_flutter` was retired upstream in 2025 and should not be used. Not in v1.

### 5.5 Transcription (P1, decision pending)

Options, in order of preference:
1. **Platform speech recognizers** via `speech_to_text` during live capture (free, on-device on recent iOS/Android, but needs recognition to run *while* recording, and quality varies).
2. **On-device Whisper** (`whisper.cpp` via FFI, tiny/base model ≈ 40–150 MB) to transcribe saved files after the fact. Best quality and fully offline, at the cost of app size; ship the model as an optional download.

Spike both before committing; spec §8 Q3.

### 5.6 Playback

`PlayerController` wraps one `just_audio` `AudioPlayer` (single active playback, spec §4.3), exposes position/duration streams, `setSpeed(1.0/1.5/2.0)`. iOS session category `playback` while playing so it works with the ring/silent switch on (user setting).

---

## 6. Import and export

### 6.1 Pipeline

```
pick file(s) ──► detect type ──► parse (isolate) ──► List<ImportCandidate>
   ──► filter + dedupe preview UI ──► user confirms ──► write in one transaction
   ──► ImportBatch row (for 24 h Undo) ──► refresh widget + streak
```

- **Detect:** `.zip` → look for `Takeout/Keep/*.json` (Keep), or `dreams.json` + `media/` (our backup). `.json` → if object with `"app": "lucid-dreams-tracker"` → backup; if object with `textContent`/`listContent` and `createdTimestampUsec` → Keep note; if array/object with arrays → generic.
- **Parsers** are pure Dart functions `List<ImportCandidate> parseX(Uint8List bytes)` with no Flutter imports, so they're unit-testable with fixture files and run in `Isolate.run`.
- **Dedupe:** `(source, importRef)` lookup, then `(dreamDate, sha1(normalizedBody))` lookup (spec §4.4.3).
- **Write:** single drift `transaction`; media files from ZIPs are extracted to `media/tmp/import-<batch>/` first and moved into place only after the transaction commits; on failure, the temp folder is deleted.

### 6.2 Google Keep parser

Keep Takeout writes one JSON file per note under `Takeout/Keep/`, alongside `.html` duplicates and attachment files. Parse only `.json`. Fields used (spec §4.4.1): `title`, `textContent`, `listContent[{text,isChecked}]`, `createdTimestampUsec`, `userEditedTimestampUsec`, `labels[{name}]`, `isPinned`, `isArchived`, `isTrashed`, `attachments[{filePath,mimetype}]`. `importRef` = file name without extension. Timestamps are **microseconds** since epoch → convert, then take the local date for `dreamDate`. Unknown fields are ignored; missing fields default safely (a note with only a title still imports).

Keep fixtures (anonymized) live in `test/fixtures/keep/` and include: text note, checklist note, labelled note, trashed note, note with audio attachment, note with unicode/emoji, empty note.

### 6.3 Dreams JSON format (v1)

Used for JSON export (spec §4.5.1), JSON import (spec §4.4, "Dreams JSON"), and as `dreams.json` inside the full backup ZIP.

```json
{
  "app": "lucid-dreams-tracker",
  "formatVersion": 1,
  "exportedAt": "2026-12-13T10:58:00Z",
  "dreams": [
    {
      "id": "0b1d…",
      "dreamDate": "2026-12-13",
      "createdAt": "2026-12-13T06:42:10Z",
      "updatedAt": "2026-12-13T06:50:02Z",
      "title": "Flying over the old school",
      "body": "…",
      "isLucid": true, "lucidity": 3, "vividness": 4, "mood": "positive",
      "isNightmare": false, "isRecurring": false, "isFavorite": true,
      "tags": ["flying", "school"], "dreamSigns": ["old school"],
      "recordings": [
        { "id": "…", "file": "media/recordings/2026/12/….m4a", "fileName": "dream_2026-12-13_0642_1.m4a",
          "mimeType": "audio/mp4", "durationMs": 83000, "sizeBytes": 664000, "included": true, "transcript": null }
      ],
      "attachments": []
    }
  ]
}
```

- JSON-only export lists recordings with `"included": false` (the audio isn't inside a `.json`). Importing such a file creates the dreams with their text and metadata; their voice notes are shown as "audio not included" placeholders that a later ZIP import of the same dreams fills in (matched by recording `id`).
- ZIP backup = `dreams.json` + `media/…` with identical relative paths, so restore is a straight copy.
- Import of a newer `formatVersion` than the app supports is refused with a clear "update the app" message.
- The schema is documented in `docs/BACKUP_FORMAT.md` (to be created with the implementation) so other tools can produce it, which also makes it the recommended target for the generic-JSON path.

### 6.4 Generic JSON

Implement key detection + mapping suggestion as described in spec §4.4.2. The mapping screen produces a `FieldMapping` object passed to a generic parser; the same parser is reused by tests with hand-written mappings.

### 6.5 Export pipeline (Dreams JSON and full backup ZIP)

```
choose scope (all / filter / date range / one dream) ──► query DB
   ──► serialize to Dreams JSON (isolate) ──► [ZIP: add media files] ──► write to media/tmp/export/
   ──► user picks Save to device or Share ──► delete temp file
```

- `ExportService` lives in `features/import_export/`. Serialization uses the same `freezed`/`json_serializable` models as the importer, so a round-trip test (export → import into an empty DB → compare) guards the format.
- JSON encoding: UTF-8, `JsonEncoder.withIndent('  ')` so files stay human-readable.
- ZIP: built with `archive`'s streaming `ZipFileEncoder` writing straight to disk (not in memory), so a journal with hundreds of MB of audio doesn't exhaust RAM. Audio is stored with `ZipFileEncoder` level 0 (`.m4a` is already compressed). Runs in `Isolate.run` with progress reported through a `SendPort`; cancellable.
- **Save to device:** `FilePicker.platform.saveFile(fileName:, bytes:)` for small JSON; for large ZIPs, pass the temp file path to the platform save dialog (Android Storage Access Framework `ACTION_CREATE_DOCUMENT`, iOS `UIDocumentPickerViewController` export) via `file_picker`. Neither needs a storage permission on any supported OS version.
- **Share:** `SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: ...)]))`. On iPad, pass `sharePositionOrigin` from the tapped button.
- Temp export files are deleted after the save/share completes, and swept on next launch if the app died.
- Record `lastExportAt` in `AppMeta` for the backup nudge (spec §4.5.4).

### 6.6 Downloading voice notes as .m4a

Voice notes are already stored as standard `.m4a` (AAC) files (§5.1), so a download is a **copy of the original file**: no transcoding, no quality loss, instant.

| Action (spec §4.5.2) | Implementation |
|---|---|
| Download one .m4a | Copy `MediaPaths.resolve(relativePath)` → platform save dialog (`file_picker` `saveFile`), suggested name `dream_YYYY-MM-DD_HHMM_<n>.m4a`, MIME `audio/mp4`. |
| Share one .m4a | `share_plus` with `XFile(path, name: suggestedName, mimeType: 'audio/mp4')`. |
| All voice notes of a dream | 1 file → same as above. 2+ files → ZIP of the files (§6.5 ZIP writer), named `dream_YYYY-MM-DD_voice-notes.zip`. |
| All voice notes (journal / filter / range) | ZIP organized as `YYYY/MM/dream_YYYY-MM-DD_HHMM_<n>.m4a` plus a small `index.json` mapping each file to its dream id, title and date. |

- `VoiceNoteFileNamer` builds names from the recording's local `createdAt` and `sortIndex`; it strips characters that are invalid on Windows/macOS/Android file systems, and the logic is unit-tested.
- The UI menu items live on the recording row (`PopupMenuButton` / `MenuAnchor`, per §9.1 stock components) and in the dream detail's overflow menu.
- If a recording's file is missing (e.g. imported from JSON without audio), the download items are disabled with the label "Audio not included".

---

## 7. Home-screen widget

Flutter can't draw home-screen widgets. Each platform gets a small native widget; Flutter shares **state** with it and receives **clicks** from it via `home_widget`.

### 7.1 Shared contract

Flutter writes these keys through `HomeWidget.saveWidgetData` after any dream create/edit/delete and at midnight:

| Key | Type | Example |
|---|---|---|
| `streak_current` | int | 12 |
| `last_capture_epoch_ms` | int / null | 1765608130000 |
| `recorded_today` | bool | true |
| `theme` | string | `dark` |

No dream text is ever shared with the widget (spec §4.6 privacy rule). Then `HomeWidget.updateWidget(androidName: 'DreamWidgetReceiver', iOSName: 'DreamWidget')`.

iOS needs an **App Group** (`group.<bundle-id>.widget`), set once via `HomeWidget.setAppGroupId`, enabled on both the Runner target and the widget extension.

### 7.2 Deep links

The widget, notification actions and app-icon shortcuts all use the same URIs, handled by `go_router`:

| URI | Route | Effect |
|---|---|---|
| `lucidtracker://capture/voice` | `/capture?mode=voice&autostart=1` | Opens capture, starts recording. |
| `lucidtracker://capture/text` | `/capture?mode=text` | Opens capture, keyboard up. |
| `lucidtracker://journal` | `/journal` | Opens the journal list. |

Register the scheme in `AndroidManifest.xml` (intent-filter on `MainActivity`) and iOS `Info.plist` (`CFBundleURLTypes`). In Dart, listen to `HomeWidget.initiallyLaunchedFromHomeWidget()` (cold start) and `HomeWidget.widgetClicked` (warm), and map the `Uri` to a route in `deep_links.dart`. To hit the < 1.5 s target (spec §4.1), the bootstrap opens the DB lazily and routes to capture **before** the journal query runs.

### 7.3 Android

- **Implementation:** Jetpack Glance (`androidx.glance:glance-appwidget`) via `home_widget`'s Glance support; class `DreamWidget : GlanceAppWidget`, receiver `DreamWidgetReceiver : HomeWidgetGlanceWidgetReceiver<DreamWidget>`.
- **Sizes:** `SizeMode.Responsive` with 2×1 and 4×1/4×2 breakpoints (spec table). Declared in `res/xml/dream_widget_info.xml` with `minWidth/minHeight`, `targetCellWidth/Height`, `resizeMode="horizontal|vertical"`, `widgetCategory="home_screen"`, preview layout for the picker (Android 12+).
- **Buttons:** `actionStartActivity` with an `Intent(ACTION_VIEW, Uri.parse("lucidtracker://capture/voice"))` targeting `MainActivity` — opening the activity directly is faster than a broadcast round-trip.
- **Colors:** read from the design tokens exported as Android color resources (`values/` + `values-night/`); Glance `ColorProviders` for dark mode. Optional dynamic color on Android 12+ if the design system allows it.
- **Midnight refresh:** `HomeWidgetBackgroundIntent` is not needed; Flutter schedules nothing in background. Instead, the widget computes "recorded today" itself from `last_capture_epoch_ms` vs. the current date on each render, and `updatePeriodMillis` = 30 min (minimum allowed) keeps it fresh. Streak shown is "as of last app open", which is accurate enough (it can only drop at midnight; widget shows "–" if `last_capture` is older than yesterday).

### 7.4 iOS

- **Implementation:** a WidgetKit extension target `DreamWidget` (Swift, SwiftUI), created in Xcode (`File ▸ New ▸ Target ▸ Widget Extension`), deployment target iOS 16.
- **Families:** `.systemSmall` (single `widgetURL` → voice capture, shows streak), `.systemMedium` (three `Link` buttons: Record, Write, Journal + streak). P1: `.accessoryCircular` lock-screen widget with `widgetURL` → voice capture.
- **Data:** `UserDefaults(suiteName: "group.<bundle-id>.widget")` reads the shared keys.
- **Timeline:** `TimelineProvider` returns an entry now and one at next local midnight with `.atEnd` policy, so "recorded today" resets on time without the app running. Flutter calls `WidgetCenter.reloadAllTimelines()` (through `home_widget.updateWidget`) on every change.
- **iOS 17+:** use `containerBackground(for: .widget)` (required, or the widget renders with a placeholder background).
- Interactive `Button(intent:)` (App Intents) is **not** used for Record: the mic cannot start from a widget extension. Links open the app instead (spec §4.6).

### 7.5 App-icon shortcuts

`quick_actions` with two items, `record` and `write`, mapped to the same deep-link routes. Cheap, and covers users who don't add widgets.

---

## 8. Notifications

- `flutter_local_notifications` with `zonedSchedule(..., matchDateTimeComponents: DateTimeComponents.time)` for the daily morning reminder, local timezone from `flutter_timezone`.
- Actions **Record** / **Write** (Android `AndroidNotificationAction` with `showsUserInterface: true`; iOS `DarwinNotificationCategory`) carrying the deep-link URIs.
- "Skip if already recorded today" (spec §4.7): when a dream is saved before the reminder time, cancel today's occurrence by scheduling the next one-shot for tomorrow instead of a repeating schedule. Implementation: maintain one-shot notifications for the next 7 days and reschedule on every app open and dream save.
- Android 13+: request `POST_NOTIFICATIONS` at onboarding step 2. Use inexact alarms (`AndroidScheduleMode.inexactAllowWhileIdle`) to avoid the `SCHEDULE_EXACT_ALARM` permission; a few minutes' drift is fine for a morning reminder.
- Reality checks (P1): N one-shot notifications at random times in the window, rescheduled daily on app open.

---

## 9. Theming

The design-system thread delivers `DESIGN_SYSTEM.md`. Implementation contract:

- `lib/core/theme/tokens.dart`: colors, type scale, spacing, radii, elevation, motion durations as `const` values, named exactly as in the design system.
- `lib/core/theme/theme.dart`: builds `ThemeData` (Material 3) for light/dark/"darker" from tokens; custom tokens exposed through a `ThemeExtension<DreamTokens>`.
- Widget colors exported once to `android/app/src/main/res/values(-night)/colors.xml` and an iOS asset catalog in the widget extension, so native widgets match.
- Capture screens force the dark/low-light theme (spec §4.1).

### 9.1 Stock components first

Use Flutter's built-in Material 3 widgets wherever one exists, styled only through `ThemeData` and component themes (`FilledButtonTheme`, `CardTheme`, `NavigationBarTheme`, etc.), not by wrapping or re-implementing them. They come with platform-tuned scrolling, ripple, focus, accessibility semantics and text scaling, which gives the smoothest UX for the least code.

| Need | Use |
|---|---|
| App shell / tabs | `Scaffold`, `NavigationBar`, `SliverAppBar` / `SearchAnchor` |
| Record button | `FloatingActionButton.large` |
| Capture controls | `FilledButton`, `IconButton.filled`, `OutlinedButton` |
| Journal list | `CustomScrollView` + `SliverList`, `ListTile`, `Card`, `Dismissible` (swipe to delete) |
| Tags / filters / mood | `FilterChip`, `InputChip`, `ChoiceChip`, `SegmentedButton` |
| Ratings (lucidity, vividness) | `Slider` with divisions |
| Dialogs and sheets | `showModalBottomSheet`, `AlertDialog`, `SnackBar` (with Undo action) |
| Dates / times | `showDatePicker`, `showTimePicker`, `CalendarDatePicker` (P1 calendar) |
| Settings | `ListTile`, `SwitchListTile`, `RadioListTile` |
| Progress | `LinearProgressIndicator`, `CircularProgressIndicator` |
| Page transitions | Theme's default `PageTransitionsTheme` (predictive back on Android) |

Custom widgets are allowed only where nothing stock fits: the live recording level meter (`CustomPainter`), the audio scrubber if `Slider` proves insufficient, and the sketch canvas (P1). iOS-feel tweaks use `.adaptive` constructors (`Switch.adaptive`, `CircularProgressIndicator.adaptive`, `showAdaptiveDialog`) rather than a separate Cupertino UI.

---

## 10. Permissions and platform config checklist

**Android `AndroidManifest.xml`**
- `RECORD_AUDIO`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MICROPHONE`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED` (re-schedule reminders), `USE_BIOMETRIC` (P1).
- Foreground service declaration with `android:foregroundServiceType="microphone"`.
- Widget receiver + `appwidget-provider` metadata.
- Deep-link intent filter for `lucidtracker://`.
- No `INTERNET` permission in release builds (strong privacy signal; Flutter adds it only for debug).

**iOS `Info.plist`**
- `NSMicrophoneUsageDescription`: "Record voice notes of your dreams. Audio stays on your device."
- `UIBackgroundModes`: `audio`.
- `CFBundleURLTypes`: `lucidtracker`.
- `NSFaceIDUsageDescription` (P1).
- App Group capability on Runner + DreamWidget.
- `PrivacyInfo.xcprivacy` privacy manifest (required by App Store): declare `UserDefaults` and file-timestamp API usage; no tracking, no data collection.

---

## 11. Testing strategy

| Layer | What | Tooling |
|---|---|---|
| Unit | Streak math (DST, midnight, imports), dreamDate defaults, Keep/backup/generic parsers against fixtures, dedupe, FTS queries, migration steps | `flutter_test`, drift in-memory DB (`NativeDatabase.memory()`), `drift_dev` schema verifier |
| Widget | Capture screen states, journal list grouping, import preview, empty states, large text | `flutter_test`, golden tests for key screens in light/dark |
| Integration (device) | Widget deep link → recording starts; record → kill app → relaunch recovers; import 1,000-note Keep fixture < 10 s; export → re-import round trip is lossless | `integration_test` on Android emulator + iOS simulator |
| Manual | Home-screen widgets on real devices (Pixel, Samsung One UI, iPhone), lock-screen recording, phone-call interruption, Bluetooth headset mic | Release checklist in `docs/RELEASE_CHECKLIST.md` |

Coverage target: 90% for `data/` and `import_export/` parsers; UI not gated by coverage.

---

## 12. CI/CD and packaging

### 12.1 CI (GitHub Actions)

`.github/workflows/ci.yml` on every PR:
1. `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`
2. `dart format --set-exit-if-changed .`, `flutter analyze`
3. `flutter test --coverage`
4. `flutter build apk --debug` (ubuntu) and `flutter build ios --no-codesign` (macos) to catch native/widget build breaks.

### 12.2 Versioning

`pubspec.yaml` `version: MAJOR.MINOR.PATCH+BUILD`. `BUILD` is a monotonically increasing integer (CI run number) used as Android `versionCode` and iOS `CFBundleVersion`. Tags `v1.0.0` trigger release workflows. Changelog in `CHANGELOG.md`.

### 12.3 Android release

- App id: `com.<owner>.lucidtracker` (final id to confirm; it can't change after first Play upload).
- Signing: upload keystore stored as base64 GitHub secret, decoded at build time into `android/key.properties`; **Play App Signing** enabled so the upload key can be reset if lost.
- Build: `flutter build appbundle --release --obfuscate --split-debug-info=build/symbols`. Keep symbols as a CI artifact for de-obfuscating crash traces.
- R8/minify on; add keep rules for Glance/`home_widget` if needed.
- Distribution: Play Console internal testing track → closed testing (Play requires 12+ testers for 14 days for new personal developer accounts before production) → production. Optionally automate upload with `fastlane supply`.
- Store listing: Data safety form = "no data collected, no data shared" (true as long as there is no network code).

### 12.4 iOS release

- Bundle id `com.<owner>.lucidtracker`, widget `com.<owner>.lucidtracker.DreamWidget`, App Group `group.com.<owner>.lucidtracker.widget`.
- Signing via Xcode automatic signing locally; in CI via `fastlane match` (certs in a private repo) or App Store Connect API key + Xcode cloud-managed signing.
- Build: `flutter build ipa --release --obfuscate --split-debug-info=build/symbols --export-options-plist=ios/ExportOptions.plist`.
- Distribution: TestFlight (internal → external testers) → App Store review. Privacy nutrition label = "Data not collected". Review note should explain background audio is used only while the user is actively recording a dream.
- Requires an Apple Developer Program membership and a Mac (or macOS CI runner) for every iOS build.

### 12.5 App size budget

Target < 25 MB Android download, < 40 MB iOS. Watch: transcription models (ship separately), fonts (subset), no unused locales.

---

## 13. Build plan (milestones)

| # | Milestone | Contents | Exit criteria |
|---|---|---|---|
| M0 | Scaffold | `flutter create`, folders, lints, Riverpod, go_router, drift with Dreams table, CI green, theme tokens stub | App runs on both platforms; CI passes. |
| M1 | Text journal | Create/edit/delete text dreams, journal list, detail, search (FTS), trash | Spec §4.2 met for text. |
| M2 | Voice | Recorder spike (formats, interruption, background, crash recovery), capture screen, playback | Record 15 min locked-screen on both OSes; kill-test recovers audio. |
| M3 | Widget + shortcuts | Android Glance widget, iOS WidgetKit, deep links, quick actions | Widget tap → recording < 1.5 s on a mid-range Android device. |
| M4 | Import / export | Keep parser, backup JSON/ZIP, generic mapper, preview, undo | 1,000-note fixture < 10 s; round-trip lossless. |
| M5 | Habit | Streaks, reminders, onboarding, settings | Spec §4.7–4.9. |
| M6 | Polish + release | Apply final design system, accessibility pass, privacy manifest, store assets, TestFlight + Play internal | Release checklist complete. |
| P1 | v1.x | Sketch/photo attachments, transcription, calendar, dream signs, reality checks, app lock, lock-screen widget | — |

---

## 14. Risks

| Risk | Mitigation |
|---|---|
| Android OEMs (Samsung, Xiaomi) kill background recording | Proper `microphone` foreground service; ADTS fallback format; in-app battery-optimization hint for affected brands. |
| iOS cold start from widget too slow for 1.5 s target | Defer DB queries and non-capture providers; measure in profile mode on device early (M3). |
| Google changes Takeout Keep JSON shape | Tolerant parser (all fields optional), fixtures, generic-JSON fallback. |
| User loses phone → loses journal (local-only) | Backup nudges (spec §4.5), OS backups include app data, ZIP backup to Files/Drive via share sheet. Cloud sync is a post-v1 decision. |
| Package abandonment | All third-party packages behind small adapters (`RecorderService`, `PlayerService`, `WidgetBridge`) so they can be swapped. |
