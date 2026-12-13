import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// Playback state for the one active voice note (spec §4.3).
class PlaybackState {
  const PlaybackState({
    this.recordingId,
    this.playing = false,
    this.position = Duration.zero,
    this.duration,
    this.speed = 1.0,
  });

  final String? recordingId;
  final bool playing;
  final Duration position;
  final Duration? duration;
  final double speed;

  PlaybackState copyWith({
    String? recordingId,
    bool? playing,
    Duration? position,
    Duration? duration,
    double? speed,
  }) => PlaybackState(
    recordingId: recordingId ?? this.recordingId,
    playing: playing ?? this.playing,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    speed: speed ?? this.speed,
  );
}

/// Adapter so tests can run without the platform player.
abstract class AudioBackend {
  Future<Duration?> load(String path);
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Stream<Duration> get positions;
  Stream<bool> get playingChanges;
  Stream<void> get completions;
  Future<void> dispose();
}

class JustAudioBackend implements AudioBackend {
  final _player = AudioPlayer();
  bool _sessionReady = false;

  @override
  Future<Duration?> load(String path) async {
    if (!_sessionReady) {
      // Plays even with the ring/silent switch on: the user pressed play.
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
      _sessionReady = true;
    }
    return _player.setFilePath(path);
  }

  @override
  Future<void> play() async {
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
  @override
  Stream<Duration> get positions => _player.positionStream;
  @override
  Stream<bool> get playingChanges => _player.playingStream;
  @override
  Stream<void> get completions => _player.processingStateStream
      .where((s) => s == ProcessingState.completed)
      .map((_) {});
  @override
  Future<void> dispose() => _player.dispose();
}

/// Reads a file's duration with a throwaway player (used by recovery).
Future<int?> probeAudioDurationMs(String path) async {
  final player = AudioPlayer();
  try {
    final d = await player.setFilePath(path);
    return d?.inMilliseconds;
  } catch (_) {
    return null;
  } finally {
    await player.dispose();
  }
}

final audioBackendProvider = Provider<AudioBackend>((ref) {
  final backend = JustAudioBackend();
  ref.onDispose(backend.dispose);
  return backend;
});

final playerProvider = NotifierProvider<PlayerController, PlaybackState>(
  PlayerController.new,
);

/// Wraps one player: starting a voice note stops the previous one.
class PlayerController extends Notifier<PlaybackState> {
  late AudioBackend _backend;
  final _subs = <StreamSubscription<Object?>>[];

  static const speeds = [1.0, 1.5, 2.0];

  @override
  PlaybackState build() {
    _backend = ref.watch(audioBackendProvider);
    _subs
      ..add(
        _backend.positions.listen((p) => state = state.copyWith(position: p)),
      )
      ..add(
        _backend.playingChanges.listen(
          (p) => state = state.copyWith(playing: p),
        ),
      )
      ..add(
        _backend.completions.listen((_) async {
          await _backend.pause();
          await _backend.seek(Duration.zero);
          if (!ref.mounted) return;
          state = state.copyWith(playing: false, position: Duration.zero);
        }),
      );
    ref.onDispose(() {
      for (final s in _subs) {
        s.cancel();
      }
    });
    return const PlaybackState();
  }

  Future<void> toggle(String recordingId, String absolutePath) async {
    if (state.recordingId == recordingId) {
      if (state.playing) {
        await _backend.pause();
        if (ref.mounted) state = state.copyWith(playing: false);
      } else {
        await _backend.play();
        if (ref.mounted) state = state.copyWith(playing: true);
      }
      return;
    }
    await _backend.stop();
    final duration = await _backend.load(absolutePath);
    await _backend.setSpeed(state.speed);
    if (!ref.mounted) return;
    state = PlaybackState(
      recordingId: recordingId,
      duration: duration,
      speed: state.speed,
      playing: true,
    );
    await _backend.play();
  }

  Future<void> seek(Duration to) async {
    await _backend.seek(to);
    if (!ref.mounted) return;
    state = state.copyWith(position: to);
  }

  Future<void> cycleSpeed() async {
    final i = speeds.indexOf(state.speed);
    final next = speeds[(i + 1) % speeds.length];
    await _backend.setSpeed(next);
    if (!ref.mounted) return;
    state = state.copyWith(speed: next);
  }

  /// Called when leaving a dream (spec §4.3).
  Future<void> stop() async {
    await _backend.stop();
    if (!ref.mounted) return;
    state = PlaybackState(speed: state.speed);
  }
}
