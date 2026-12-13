import 'package:material_ui/material_ui.dart';

/// Live recording level meter (blueprint §9.1: one of the few custom
/// painters). Bars are newest on the right.
class LevelMeter extends StatelessWidget {
  const LevelMeter({
    super.key,
    required this.levels,
    required this.color,
    this.height = 72,
    this.bars = 48,
  });

  final List<double> levels;
  final Color color;
  final double height;
  final int bars;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _LevelPainter(List.of(levels), color, bars)),
    ),
  );
}

class _LevelPainter extends CustomPainter {
  _LevelPainter(this.levels, this.color, this.bars);
  final List<double> levels;
  final Color color;
  final int bars;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = size.width / bars;
    final barWidth = gap * 0.5;
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barWidth;
    final mid = size.height / 2;
    for (var i = 0; i < bars; i++) {
      final idx = levels.length - bars + i;
      final v = idx >= 0 ? levels[idx] : 0.0;
      final h = (size.height * 0.9 * v).clamp(barWidth, size.height);
      final x = gap * i + gap / 2;
      paint.color = color.withValues(alpha: idx >= 0 ? 1 : 0.25);
      canvas.drawLine(Offset(x, mid - h / 2), Offset(x, mid + h / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_LevelPainter old) => true;
}
