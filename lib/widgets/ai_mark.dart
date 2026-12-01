import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The Lumo IA spark, same glyph as the landing (components/ai-mark.tsx).
class AiSpark extends StatelessWidget {
  const AiSpark({super.key, this.size = 16, this.color = LumoColors.ai});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _SparkPainter(color));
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
class AiMark extends StatefulWidget {
  const AiMark({super.key, this.size = 32});
  final double size;

  @override
  State<AiMark> createState() => _AiMarkState();
}

class _AiMarkState extends State<AiMark> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final t = reduceMotion ? 0.5 : _pulse.value;
        return Transform.scale(
          scale: 0.985 + 0.03 * t,
          child: Container(
            width: widget.size,
            height: widget.size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.size * 0.3),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF9A7BFF),
                  Color(0xFF6A4DFF),
                  Color(0xFFB04DFF),
                ],
                stops: [0, 0.55, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: LumoColors.ai.withValues(alpha: 0.32 + 0.16 * t),
                  blurRadius: 12 + 6 * t,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: AiSpark(size: widget.size * 0.55, color: Colors.white),
          ),
        );
      },
    );
  }
}
