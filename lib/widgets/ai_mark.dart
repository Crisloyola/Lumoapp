import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The Lumo IA spark, same glyph as the landing (components/ai-mark.tsx).
class AiSpark extends StatelessWidget {
  const AiSpark({super.key, this.size = 16, this.color = LumoColors.ai});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _SparkPainter(color));
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final path = Path()
      ..moveTo(12 * s, 2 * s)
      ..cubicTo(12.6 * s, 7.6 * s, 16.4 * s, 11.4 * s, 22 * s, 12 * s)
      ..cubicTo(16.4 * s, 12.6 * s, 12.6 * s, 16.4 * s, 12 * s, 22 * s)
      ..cubicTo(11.4 * s, 16.4 * s, 7.6 * s, 12.6 * s, 2 * s, 12 * s)
      ..cubicTo(7.6 * s, 11.4 * s, 11.4 * s, 7.6 * s, 12 * s, 2 * s)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.color != color;
}

/// The spark on the violet gradient tile.
class AiMark extends StatelessWidget {
  const AiMark({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9A7BFF), Color(0xFF6A4DFF), Color(0xFFB04DFF)],
          stops: [0, 0.55, 1],
        ),
        boxShadow: [
          BoxShadow(color: LumoColors.ai.withValues(alpha: 0.45), blurRadius: 14, offset: const Offset(0, 6)),
        ],
      ),
      child: AiSpark(size: size * 0.55, color: Colors.white),
    );
  }
}
