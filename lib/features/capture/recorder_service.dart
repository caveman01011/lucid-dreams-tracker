import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';

/// Voice note quality (spec §3.2 / §4.9, blueprint §5.1).
enum AudioQuality {
  standard(sampleRate: 32000, bitRate: 64000),
  high(sampleRate: 44100, bitRate: 128000);

  const AudioQuality({required this.sampleRate, required this.bitRate});
  final int sampleRate;
  final int bitRate;
}

/// Thin adapter over the `record` package so it can be swapped or faked
/// (blueprint §14).
abstract class RecorderService {
  Future<bool> hasPermission();

  /// Starts an AAC-LC `.m4a` recording at [path].
  Future<void> start(String path, AudioQuality quality);
  Future<void> pause();
  Future<void> resume();

  /// Stops and finalizes the file. Returns its path.
  Future<String?> stop();
  Future<void> cancel();

  /// Input level in dBFS (about -60 silent … 0 loud).
  Stream<double> levels();

  /// Fires when another app or a phone call takes the microphone.
  Stream<void> interruptions();

  Future<void> dispose();
}

class RecordRecorderService implements RecorderService {
  final _recorder = AudioRecorder();

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start(String path, AudioQuality quality) async {
    await File(path).parent.create(recursive: true);
    await _recorder.start(
      RecordConfig(
        encoder: AudioEncoder.aacLc,
        numChannels: 1,
        sampleRate: quality.sampleRate,
        bitRate: quality.bitRate,
        autoGain: true,
        noiseSuppress: true,
        echoCancel: false,
        // We stop and save ourselves on interruption (spec §3.2).
        audioInterruption: AudioInterruptionMode.none,
      ),
      path: path,
    );
  }

  @override
  Future<void> pause() => _recorder.pause();

  @override
  Future<void> resume() => _recorder.resume();

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Future<void> cancel() => _recorder.cancel();

  @override
  Stream<double> levels() => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 80))
      .map((a) => a.current);

  @override
  Stream<void> interruptions() async* {
    final session = await AudioSession.instance;
    yield* session.interruptionEventStream
        .where((e) => e.begin && e.type != AudioInterruptionType.duck)
        .map((_) {});
  }

  @override
  Future<void> dispose() => _recorder.dispose();
}

/// Android 14+ needs a `microphone` foreground service to keep recording
/// while the screen is locked (blueprint §5.2). The native side lives in
/// `android/app/src/main/kotlin/.../RecordingService.kt`. On iOS the
/// `audio` background mode does the job, so these calls are no-ops.
class RecordingForegroundService {
  RecordingForegroundService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('lucidtracker/recording');

  final MethodChannel _channel;
  final _stopRequests = StreamController<void>.broadcast();
  bool _listening = false;

  /// Taps on the notification's Stop action.
  Stream<void> get stopRequests {
    if (!_listening && Platform.isAndroid) {
      _listening = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'stopRequested') _stopRequests.add(null);
      });
    }
    return _stopRequests.stream;
  }

  Future<void> start() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('start');
    } on PlatformException {
      // Recording still works in the foreground without the service.
    } on MissingPluginException {
      // Not available (tests, older builds).
    }
  }

  Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      // Ignore.
    } on MissingPluginException {
      // Ignore.
    }
  }
}
