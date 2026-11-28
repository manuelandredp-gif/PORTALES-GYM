import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/models/gym_dashboard.dart';
import '../../../design_system/design_system.dart';

const weekdayNames = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

/// Visitas por día; el resumen textual va en la etiqueta semántica.
class AttendanceBars extends StatelessWidget {
  const AttendanceBars({super.key, required this.days});
  final List<AttendanceDay> days;

  @override
  Widget build(BuildContext context) {
    final total = days.fold<int>(0, (s, d) => s + d.visits);
    final peak = days.isEmpty
        ? null
        : days.reduce((a, b) => b.visits > a.visits ? b : a);
    final summary = peak == null || total == 0
        ? 'Sin visitas registradas en el periodo.'
        : '$total visitas en ${days.length} días; promedio ${(total / days.length).toStringAsFixed(1)} por día; '
              'día con más visitas: ${DateFormat('dd/MM').format(peak.day)} (${peak.visits}).';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: summary,
          excludeSemantics: true,
          child: SizedBox(
            height: 140,
            child: CustomPaint(painter: _BarsPainter(days)),
          ),
        ),
        const SizedBox(height: AppEspaciado.s),
        Text(summary),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.days);
  final List<AttendanceDay> days;
  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;
    final top = math.max(1, days.map((d) => d.visits).reduce(math.max));
    final width = size.width / days.length;
    final paint = Paint()..color = AppColores.acento;
    for (var i = 0; i < days.length; i++) {
      final h = (size.height - 4) * days[i].visits / top;
      canvas.drawRect(
        Rect.fromLTWH(
          i * width + 1,
          size.height - h,
          math.max(1, width - 2),
          h,
        ),
        paint,
      );
    }
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      Paint()..color = AppColores.textoTenue,
    );
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.days != days;
}

/// Mapa de llegadas promedio por día de semana y hora. Cada celda muestra el
/// número; el color solo refuerza el nivel (pico/alta/baja del MVP).
class OccupancyGrid extends StatelessWidget {
  const OccupancyGrid({super.key, required this.cells});
  final List<OccupancyCell> cells;

  @override
  Widget build(BuildContext context) {
    if (cells.isEmpty) {
      return const Text('Sin entradas registradas en el periodo.');
    }
    final hours = cells.map((c) => c.hour).toSet().toList()..sort();
    final byKey = {for (final c in cells) (c.weekday, c.hour): c};
    final busiest = cells.reduce(
      (a, b) => b.avgArrivals > a.avgArrivals ? b : a,
    );
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hora con más llegadas: ${weekdayNames[busiest.weekday - 1]} ${busiest.hour}:00 '
          '(${busiest.avgArrivals.toStringAsFixed(1)} en promedio, nivel ${busiest.level}).',
        ),
        const SizedBox(height: AppEspaciado.s),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            children: [
              TableRow(
                children: [
                  const SizedBox.shrink(),
                  for (final h in hours)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text('${h}h', style: textos.labelSmall),
                    ),
                ],
              ),
              for (var day = 1; day <= 7; day++)
                TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text(
                        weekdayNames[day - 1],
                        style: textos.labelMedium,
                      ),
                    ),
                    for (final h in hours) _Cell(byKey[(day, h)]),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.cell);
  final OccupancyCell? cell;
  @override
  Widget build(BuildContext context) {
    final value = cell?.avgArrivals ?? 0;
    final (background, foreground) = switch (cell?.level) {
      'pico' => (AppColores.alertaFondo, AppColores.alertaTexto),
      'alta' => (AppColores.acentoTinte22, AppColores.acentoTexto),
      _ when value > 0 => (AppColores.superficie3, AppColores.texto),
      _ => (AppColores.superficie2, AppColores.textoTenue),
    };
    return Tooltip(
      message: cell == null ? 'Sin llegadas' : 'Nivel ${cell!.level}',
      child: Container(
        margin: const EdgeInsets.all(1),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        color: background,
        child: Text(
          value == 0 ? '–' : value.toStringAsFixed(1),
          style: TextStyle(
            color: foreground,
            fontWeight: cell?.level == 'pico' ? FontWeight.w700 : null,
          ),
        ),
      ),
    );
  }
}
