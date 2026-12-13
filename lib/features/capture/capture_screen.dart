import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/color_schemes.dart';
import '../../core/theme/dream_colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../settings/theme_controller.dart';
import 'recording_session.dart';
import 'widgets/level_meter.dart';
import 'widgets/record_button.dart';

enum CaptureMode { voice, text }

/// Voice capture route (spec §4.1 voice-first flow, design system §7.2).
///
/// Opens straight into recording when [autostart] is set and the mic
/// permission is granted. Leaving the screen saves whatever was recorded.
class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({
    super.key,
    required this.mode,
    this.autostart = false,
    this.dreamId,
  });

  final CaptureMode mode;
  final bool autostart;

  /// Add the voice note to this dream instead of creating a new one.
  final String? dreamId;

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  late final RecordingSession _session;
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    _session = RecordingSession(
      recorder: ref.read(recorderFactoryProvider)(),
      repository: ref.read(dreamRepositoryProvider),
      media: ref.read(mediaPathsProvider),
      quality: ref.read(audioQualityProvider),
      foreground: ref.read(foregroundServiceProvider),
      clock: ref.read(clockProvider),
      dreamId: widget.dreamId,
    )..addListener(_onSession);
    if (widget.autostart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _session.start());
    }
  }

  void _onSession() {
    if (!mounted) return;
    setState(() {});
    if (_session.phase == RecordingPhase.saved && !_navigating) {
      _navigating = true;
      final id = _session.dreamId!;
      if (widget.dreamId != null) {
        context.pop();
      } else {
        // Land on the dream with the keyboard closed (spec §4.1 step 4).
        context.pushReplacement('/dream/$id');
      }
    }
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    final session = _session;
    final recorder = session.recorder;
    // Leaving always saves what was recorded (spec §4.1 step 5).
    unawaited(
      session.stopAndSave().whenComplete(() async {
        session.dispose();
        await recorder.dispose();
      }),
    );
    super.dispose();
  }

  Future<void> _confirmDiscard() async {
    final ok = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this recording?'),
        content: const Text('The voice note will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep recording'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _session.discard();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    // Capture never flashes bright white (spec §4.1): always a dark sky.
    final themed = Theme.of(context).brightness == Brightness.dark
        ? Theme.of(context)
        : buildTheme(DreamSky.dusk);
    return Theme(
      data: themed,
      child: Builder(builder: _build),
    );
  }

  Widget _build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dream = context.dream;
    final s = _session;
    final active = s.isActive;
    final now = ref.watch(clockProvider)();

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        backgroundColor: cs.surface,
        leading: CloseButton(onPressed: () => context.pop()),
        title: Text(
          widget.dreamId == null ? 'Record dream' : 'Add voice note',
          style: text.titleLarge,
        ),
        actions: [
          if (active)
            Padding(
              padding: const EdgeInsets.only(right: Space.lg),
              child: Text(
                '${s.phase == RecordingPhase.paused ? '❚❚' : '●'} REC ${DateFormat('a hh:mm').format(now)}',
                style: text.labelMedium?.copyWith(
                  color: dream.recordActive,
                  shadows: [
                    Shadow(
                      color: dream.recordActive.withValues(alpha: 0.6),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.xl),
          child: Column(
            children: [
              const SizedBox(height: Space.xl),
              Text(
                _prompt(s.phase),
                style: dream.accent,
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              Semantics(
                liveRegion: true,
                label: 'Elapsed ${_spoken(s.elapsed)}',
                excludeSemantics: true,
                child: Text(
                  _clock(s.elapsed),
                  style: text.displayLarge?.copyWith(
                    fontFamily: FontFamilies.mono,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (s.nearLimit && active)
                Text(
                  'Stops automatically at 15:00',
                  style: text.labelMedium?.copyWith(color: cs.error),
                ),
              const SizedBox(height: Space.xl),
              LevelMeter(
                levels: s.phase == RecordingPhase.recording
                    ? s.levels
                    : const [],
                color: cs.tertiary,
              ),
              const Spacer(),
              if (s.phase == RecordingPhase.permissionDenied)
                _PermissionNotice(onRetry: s.start)
              else if (s.phase == RecordingPhase.error)
                Text(
                  'Recording failed. Anything recorded so far will be recovered next time you open the app.',
                  style: text.bodyMedium?.copyWith(color: cs.error),
                  textAlign: TextAlign.center,
                ),
              RecordButton(
                recording: active,
                onPressed: switch (s.phase) {
                  RecordingPhase.idle ||
                  RecordingPhase.permissionDenied ||
                  RecordingPhase.error => s.start,
                  RecordingPhase.recording ||
                  RecordingPhase.paused => s.stopAndSave,
                  _ => null,
                },
              ),
              const SizedBox(height: Space.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton.icon(
                    onPressed: active ? _confirmDiscard : null,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Discard'),
                  ),
                  TextButton.icon(
                    onPressed: active ? s.togglePause : null,
                    icon: Icon(
                      s.phase == RecordingPhase.paused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                    ),
                    label: Text(
                      s.phase == RecordingPhase.paused ? 'Resume' : 'Pause',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.xl),
            ],
          ),
        ),
      ),
    );
  }

  String _prompt(RecordingPhase p) => switch (p) {
    RecordingPhase.recording => 'tell me everything…',
    RecordingPhase.paused => 'take your time',
    RecordingPhase.saving || RecordingPhase.saved => 'saved',
    _ => 'what did you dream?',
  };

  static String _clock(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  static String _spoken(Duration d) =>
      '${d.inMinutes} minutes ${d.inSeconds % 60} seconds';
}

class _PermissionNotice extends StatelessWidget {
  const _PermissionNotice({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.lg),
    child: Column(
      children: [
        Text(
          'Microphone access is needed to record voice notes. Audio stays on your device.',
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        TextButton(onPressed: onRetry, child: const Text('Allow microphone')),
      ],
    ),
  );
}
