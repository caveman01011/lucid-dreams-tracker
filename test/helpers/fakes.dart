import 'dart:async';
import 'dart:io';

import 'package:lucidtracker/features/reminders/notifications.dart';
import 'package:lucidtracker/features/capture/recorder_service.dart';
import 'package:lucidtracker/features/import_export/export_service.dart';
import 'package:lucidtracker/features/import_export/file_gateway.dart';
import 'package:lucidtracker/features/playback/player_controller.dart';
import 'package:lucidtracker/features/widget_bridge/widget_bridge.dart';

class FakeRecorder implements RecorderService {
  FakeRecorder({this.permission = true});

  bool permission;
  String? path;
  final calls = <String>[];
  final levelCtrl = StreamController<double>.broadcast();
  final interruptCtrl = StreamController<void>.broadcast();

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<void> start(String path, AudioQuality quality) async {
    calls.add('start');
    this.path = path;
    // Sync I/O keeps widget tests deterministic under fake async.
    File(path).parent.createSync(recursive: true);
    File(path).writeAsBytesSync(List.filled(8 * 1024, 7));
  }

  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> resume() async => calls.add('resume');
  @override
  Future<String?> stop() async {
    calls.add('stop');
    return path;
  }

  @override
  Future<void> cancel() async {
    calls.add('cancel');
    final p = path;
    if (p != null && File(p).existsSync()) File(p).deleteSync();
  }

  @override
  Stream<double> levels() => levelCtrl.stream;
  @override
  Stream<void> interruptions() => interruptCtrl.stream;
  @override
  Future<void> dispose() async {}
}

class FakeAudioBackend implements AudioBackend {
  final calls = <String>[];
  final _pos = StreamController<Duration>.broadcast();
  final _playing = StreamController<bool>.broadcast();
  final _done = StreamController<void>.broadcast();

  @override
  Future<Duration?> load(String path) async {
    calls.add('load ${path.split('/').last}');
    return const Duration(seconds: 3);
  }

  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> seek(Duration position) async => calls.add('seek');
  @override
  Future<void> setSpeed(double speed) async => calls.add('speed $speed');
  @override
  Stream<Duration> get positions => _pos.stream;
  @override
  Stream<bool> get playingChanges => _playing.stream;
  @override
  Stream<void> get completions => _done.stream;
  @override
  Future<void> dispose() async {}
}

class FakeWidgetHost implements WidgetHost {
  final saved = <Map<String, Object?>>[];
  int refreshes = 0;

  @override
  Future<void> save(Map<String, Object?> data) async => saved.add(data);

  @override
  Future<void> refresh() async => refreshes++;
}

class FakeFileGateway implements FileGateway {
  FakeFileGateway({this.picked = const []});
  List<String> picked;
  final saved = <String>[];
  final shared = <String>[];

  @override
  Future<List<String>> pickImportFiles() async => picked;

  @override
  Future<bool> save(ExportFile file) async {
    saved.add(file.fileName);
    return true;
  }

  @override
  Future<void> share(ExportFile file) async => shared.add(file.fileName);
}

class FakeNotifications implements NotificationsPort {
  bool grant = true;
  final scheduled = <int, DateTime>{};
  Uri? launch;

  @override
  Future<void> init(void Function(Uri) onOpen) async {}

  @override
  Future<bool> requestPermission() async => grant;

  @override
  Future<void> scheduleReminder(int id, DateTime at) async =>
      scheduled[id] = at;

  @override
  Future<void> cancelReminders() async => scheduled.clear();

  @override
  Future<Uri?> launchUri() async => launch;
}
