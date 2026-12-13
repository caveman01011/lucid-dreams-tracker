import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/storage/media_paths.dart';
import '../../data/repositories/dream_repository.dart';
import 'recorder_service.dart';

enum RecordingPhase {
  idle,
  starting,
  recording,
  paused,
  saving,
  saved,
  discarded,
  permissionDenied,
  error,
}

/// One voice capture (spec §3.2, blueprint §5.2):
/// idle → starting → recording ⇄ paused → saving → saved | discarded | error.
///
/// Records into `media/tmp/<uuid>.m4a`, then moves the file to
/// `media/recordings/YYYY/MM/` and inserts the row. If the app dies mid-way,
/// the temp file is recovered on next launch.
class RecordingSession extends ChangeNotifier {
  RecordingSession({
    required this.recorder,
    required this.repository,
    required this.media,
    required this.quality,
    this.dreamId,
    this.foreground,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  static const maxLength = Duration(minutes: 15);
  static const warnAt = Duration(minutes: 14);
  static const minLength = Duration(seconds: 1);

  final RecorderService recorder;
  final DreamRepository repository;
  final MediaPaths media;
  final AudioQuality quality;
  final RecordingForegroundService? foreground;
  final DateTime Function() _now;

  /// Dream to attach to; null creates a new dream on save.
  String? dreamId;

  RecordingPhase phase = RecordingPhase.idle;
  Object? error;

  /// Recent input levels in 0..1, newest last, for the level meter.
  final List<double> levels = [];
  static const levelHistory = 48;

  Duration _accumulated = Duration.zero;
  DateTime? _runningSince;
  DateTime? _startedAt;
  String? _recordingId;
  String? _tmpPath;
  Timer? _ticker;
  final _subs = <StreamSubscription<void>>[];
  bool _disposed = false;

  Duration get elapsed {
    final since = _runningSince;
    return since == null
        ? _accumulated
        : _accumulated + _now().difference(since);
  }

  bool get isActive =>
      phase == RecordingPhase.recording || phase == RecordingPhase.paused;
  bool get nearLimit => elapsed >= warnAt;

  Future<void> start() async {
    if (phase != RecordingPhase.idle &&
        phase != RecordingPhase.permissionDenied &&
        phase != RecordingPhase.error) {
      return;
    }
    _set(RecordingPhase.starting);
    try {
      if (!await recorder.hasPermission()) {
        _set(RecordingPhase.permissionDenied);
        return;
      }
      _recordingId = const Uuid().v4();
      await media.tmp.create(recursive: true);
      _tmpPath = p.join(media.tmp.path, '$_recordingId.m4a');
      await foreground?.start();
      await recorder.start(_tmpPath!, quality);
      _startedAt = _now();
      _runningSince = _startedAt;
      _accumulated = Duration.zero;
      _subs
        ..add(recorder.levels().listen(_onLevel))
        ..add(recorder.interruptions().listen((_) => stopAndSave()));
      if (foreground != null) {
        _subs.add(foreground!.stopRequests.listen((_) => stopAndSave()));
      }
      _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (elapsed >= maxLength) {
          stopAndSave();
        } else {
          _notify();
        }
      });
      _set(RecordingPhase.recording);
    } catch (e) {
      error = e;
      await foreground?.stop();
      _set(RecordingPhase.error);
    }
  }

  void _onLevel(double dbfs) {
    final v = ((dbfs + 60) / 60).clamp(0.0, 1.0);
    levels.add(v);
    if (levels.length > levelHistory) levels.removeAt(0);
  }

  Future<void> pause() async {
    if (phase != RecordingPhase.recording) return;
    await recorder.pause();
    _accumulated = elapsed;
    _runningSince = null;
    _set(RecordingPhase.paused);
  }

  Future<void> resume() async {
    if (phase != RecordingPhase.paused) return;
    await recorder.resume();
    _runningSince = _now();
    _set(RecordingPhase.recording);
  }

  Future<void> togglePause() =>
      phase == RecordingPhase.paused ? resume() : pause();

  /// Stops and saves. Returns the dream id, or null if nothing was kept.
  Future<String?> stopAndSave() async {
    if (!isActive) return phase == RecordingPhase.saved ? dreamId : null;
    final duration = elapsed;
    _stopTimers();
    _set(RecordingPhase.saving);
    try {
      final path = await recorder.stop() ?? _tmpPath!;
      await foreground?.stop();
      final file = File(path);
      if (duration < minLength || !await file.exists()) {
        // Accidental tap: discard (spec §3.2).
        if (await file.exists()) await file.delete();
        _set(RecordingPhase.discarded);
        return null;
      }
      final rel = MediaPaths.newRecordingPath(_startedAt!, id: _recordingId);
      final dest = File(media.resolve(rel));
      await dest.parent.create(recursive: true);
      await file.rename(dest.path);
      dreamId = await repository.addRecording(
        dreamId: dreamId,
        recordingId: _recordingId!,
        relativePath: rel,
        durationMs: duration.inMilliseconds,
        sizeBytes: await dest.length(),
        createdAt: _startedAt,
      );
      _set(RecordingPhase.saved);
      return dreamId;
    } catch (e) {
      // The temp file stays where it is and is recovered on next launch.
      error = e;
      _set(RecordingPhase.error);
      return null;
    }
  }

  /// Throws the recording away (after the UI confirmed).
  Future<void> discard() async {
    _stopTimers();
    if (isActive || phase == RecordingPhase.starting) {
      await recorder.cancel();
      await foreground?.stop();
    }
    final tmp = _tmpPath;
    if (tmp != null && await File(tmp).exists()) await File(tmp).delete();
    _set(RecordingPhase.discarded);
  }

  void _stopTimers() {
    _ticker?.cancel();
    _ticker = null;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    if (_runningSince != null) {
      _accumulated = elapsed;
      _runningSince = null;
    }
  }

  void _set(RecordingPhase next) {
    phase = next;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTimers();
    super.dispose();
  }
}
