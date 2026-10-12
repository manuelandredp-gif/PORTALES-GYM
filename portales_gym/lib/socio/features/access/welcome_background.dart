import 'package:flutter/material.dart';

/// Pesas de fondo sin imágenes, animaciones ni interacción.
class WelcomeBackground extends StatelessWidget {
  const WelcomeBackground({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _WeightsPainter(Theme.of(context).colorScheme.primary),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _WeightsPainter extends CustomPainter {
  const _WeightsPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.075)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    _weight(
      canvas,
      Offset(size.width * 0.13, size.height * 0.16),
      -0.55,
      1.1,
      paint,
    );
    _weight(
      canvas,
      Offset(size.width * 0.85, size.height * 0.78),
      0.55,
      1.4,
      paint,
    );
    paint.color = color.withValues(alpha: 0.035);
    canvas.drawCircle(
      Offset(size.width * 0.95, size.height * 0.27),
      100,
      paint,
    );
    canvas.drawCircle(Offset(size.width * 0.03, size.height * 0.88), 70, paint);
  }

  void _weight(
    Canvas canvas,
    Offset center,
    double angle,
    double scale,
    Paint paint,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-42, -6, 84, 12),
        const Radius.circular(4),
      ),
      paint,
    );
    for (final side in [-1.0, 1.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(side * 44, 0), width: 16, height: 66),
          const Radius.circular(5),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(side * 60, 0), width: 14, height: 46),
          const Radius.circular(4),
        ),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WeightsPainter oldDelegate) => oldDelegate.color != color;
}
