import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dream_colors.dart';
import '../../../core/theme/tokens.dart';

/// RecordButton (design system §6.2): the warm object on the screen.
/// Idle shows a mic; recording shows a stop icon with a breathing halo.
class RecordButton extends StatefulWidget {
  const RecordButton({
    super.key,
    required this.recording,
    required this.onPressed,
    this.size = 112,
  });

  final bool recording;
  final VoidCallback? onPressed;
  final double size;

  @override
  State<RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<RecordButton>
    with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: MotionDurations.breath,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(RecordButton old) {
    super.didUpdateWidget(old);
    _syncAnimation();
  }

  void _syncAnimation() {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (widget.recording && !reduce) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else {
      _breath.stop();
      _breath.value = widget.recording ? 0.5 : 0;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fill = widget.recording ? context.dream.recordActive : cs.tertiary;
    final enabled = widget.onPressed != null;
    final s = widget.size;

    return Semantics(
      button: true,
      label: widget.recording ? 'Stop and save recording' : 'Start recording',
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.38,
        child: SizedBox(
          width: s * 1.6,
          height: s * 1.6,
          child: AnimatedBuilder(
            animation: _breath,
            builder: (context, child) {
              final t = Curves.easeInOut.transform(_breath.value);
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (widget.recording) ...[
                    _Halo(size: s * (1.25 + 0.3 * t), color: fill, alpha: 0.18),
                    _Halo(size: s * (1.1 + 0.15 * t), color: fill, alpha: 0.36),
                  ],
                  child!,
                ],
              );
            },
            child: Material(
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              color: Colors.transparent,
              child: Ink(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.3, -0.4),
                    colors: [Color.lerp(fill, Colors.white, 0.45)!, fill],
                  ),
                  boxShadow: enabled
                      ? [
                          BoxShadow(
                            color: fill.withValues(alpha: 0.55),
                            blurRadius: 40,
                            offset: const Offset(0, 18),
                          ),
                        ]
                      : null,
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: enabled
                      ? () {
                          HapticFeedback.mediumImpact();
                          widget.onPressed!();
                        }
                      : null,
                  child: Icon(
                    widget.recording ? Icons.stop_rounded : Icons.mic_rounded,
                    size: s * 0.42,
                    color: cs.onTertiary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Halo extends StatelessWidget {
  const _Halo({required this.size, required this.color, required this.alpha});
  final double size;
  final Color color;
  final double alpha;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withValues(alpha: alpha),
    ),
  );
}
