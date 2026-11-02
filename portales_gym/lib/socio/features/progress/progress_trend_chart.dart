import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Línea temporal simple para una medida; el texto equivalente va en
/// `semanticLabel` porque el gráfico no es legible por lector de pantalla.
class ProgressTrendChart extends StatelessWidget {
  const ProgressTrendChart({
    super.key,
    required this.points,
    required this.semanticLabel,
  });
  final List<(DateTime, double)> points;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    excludeSemantics: true,
    child: SizedBox(
      height: 120,
      width: double.infinity,
      child: CustomPaint(
        painter: _TrendPainter(points, Theme.of(context).colorScheme.primary),
      ),
    ),
  );
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.points, this.color);
  final List<(DateTime, double)> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final values = points.map((p) => p.$2).toList();
    final low = values.reduce(math.min) - 1, high = values.reduce(math.max) + 1;
    final first = points.first.$1.millisecondsSinceEpoch.toDouble();
    final range = math.max(
      1.0,
      points.last.$1.millisecondsSinceEpoch.toDouble() - first,
    );
    final line = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final dot = Paint()..color = color;
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? size.width / 2
          : 8 +
                (size.width - 16) *
                    (points[i].$1.millisecondsSinceEpoch - first) /
                    range;
      final y = 8 + (size.height - 16) * (1 - (values[i] - low) / (high - low));
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      canvas.drawCircle(Offset(x, y), 4, dot);
    }
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.points != points || old.color != color;
}
