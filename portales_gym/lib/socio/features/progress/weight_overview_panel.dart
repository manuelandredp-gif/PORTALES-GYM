import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/attendance_history.dart';
import '../../../core/models/weight_trend.dart';
import '../../member_plan_preferences.dart';
import '../../widgets/member_feature_widgets.dart';
import '../nutrition/nutrition_extras.dart';
import '../training/weight_history_panel.dart';
import 'progress_overview_providers.dart';

class WeightOverviewPanel extends ConsumerWidget {
  const WeightOverviewPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(memberPlanPreferencesProvider);
    final rawGoal = preferences.value?.number('target_weight_kg');
    final goal =
        rawGoal != null && rawGoal.isFinite && rawGoal >= 20 && rawGoal <= 400
        ? rawGoal
        : null;
    return ref
        .watch(weightTrendProvider)
        .when(
          loading: () => const MemberPanel(
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => MemberPanel(
            child: Column(
              children: [
                const Text('No se pudo consultar tu historial de peso.'),
                TextButton(
                  onPressed: () => ref.invalidate(weightHistoryProvider),
                  child: const Text('Reintentar historial de peso'),
                ),
              ],
            ),
          ),
          data: (trend) => MemberPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (trend.points.isEmpty) ...[
                  const Text(
                    'Tu peso, en perspectiva',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Registra tu primer peso para comenzar a ver su evolución.',
                  ),
                ] else
                  WeightOverviewContent(trend: trend),
                const SizedBox(height: 14),
                WeightGoalSummary(
                  trend: trend,
                  goal: goal,
                  onGoal: preferences.hasValue
                      ? () => showDialog<void>(
                          context: context,
                          builder: (_) => const WeightGoalDialog(),
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => showMemberPanel(
                      context,
                      'Registrar peso',
                      const WeightHistoryPanel(),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Registrar peso'),
                  ),
                ),
                if (preferences.hasError)
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(memberPlanPreferencesProvider),
                    child: const Text('Reintentar carga de tu meta'),
                  ),
              ],
            ),
          ),
        );
  }
}

class WeightOverviewContent extends StatelessWidget {
  const WeightOverviewContent({super.key, required this.trend});
  final WeightTrend trend;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) {
      final stacked =
          c.maxWidth < 280 || MediaQuery.textScalerOf(context).scale(14) > 20;
      final change = trend.change!;
      final intro = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tu peso,\nen perspectiva',
            style: TextStyle(
              fontSize: 20,
              height: 1.1,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Evolución de tu peso en el tiempo.',
            style: TextStyle(fontSize: 13, color: Color(0xFFBEC8CE)),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: memberGold.withValues(alpha: .13),
              border: Border.all(color: memberGold.withValues(alpha: .4)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${change > 0
                  ? '+'
                  : change < 0
                  ? '−'
                  : ''}${change.abs().toStringAsFixed(1)} kg',
              style: const TextStyle(
                color: memberGold,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Desde el primer registro',
            style: TextStyle(fontSize: 11, color: Color(0xFFBEC8CE)),
          ),
        ],
      );
      return stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                intro,
                const SizedBox(height: 16),
                WeightOverviewChart(points: trend.points),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: intro),
                const SizedBox(width: 12),
                Expanded(
                  flex: 6,
                  child: WeightOverviewChart(points: trend.points),
                ),
              ],
            );
    },
  );
}

class WeightGoalSummary extends StatelessWidget {
  const WeightGoalSummary({
    super.key,
    required this.trend,
    required this.goal,
    required this.onGoal,
  });
  final WeightTrend trend;
  final double? goal;
  final VoidCallback? onGoal;
  @override
  Widget build(BuildContext context) {
    final progress = trend.progressTo(goal);
    final children = [
      _WeightValue(
        icon: Icons.monitor_weight_outlined,
        label: 'Peso actual',
        value: trend.current == null
            ? '—'
            : '${trend.current!.toStringAsFixed(1)} kg',
      ),
      Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onGoal,
          borderRadius: BorderRadius.circular(10),
          child: _WeightValue(
            icon: Icons.track_changes,
            label: 'Meta',
            value: goal == null ? 'Definir' : '${goal!.toStringAsFixed(1)} kg',
          ),
        ),
      ),
      _WeightValue(
        icon: Icons.trending_up,
        label: 'Progreso',
        value: progress == null ? '—' : '${(progress * 100).round()}%',
        progress: progress,
      ),
    ];
    return MemberPanel(
      padding: const EdgeInsets.all(10),
      child: LayoutBuilder(
        builder: (_, c) =>
            c.maxWidth < 240 || MediaQuery.textScalerOf(context).scale(12) > 18
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final child in children)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: child,
                    ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final child in children) Expanded(child: child),
                ],
              ),
      ),
    );
  }
}

class _WeightValue extends StatelessWidget {
  const _WeightValue({
    required this.icon,
    required this.label,
    required this.value,
    this.progress,
  });
  final IconData icon;
  final String label, value;
  final double? progress;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    child: Row(
      children: [
        if (progress == null)
          Icon(icon, color: memberGold, size: 20)
        else
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 3,
              color: memberGreen,
              backgroundColor: const Color(0xFF26343C),
            ),
          ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 10, color: Color(0xFFBEC8CE)),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class WeightGoalDialog extends ConsumerStatefulWidget {
  const WeightGoalDialog({super.key});
  @override
  ConsumerState<WeightGoalDialog> createState() => _WeightGoalDialogState();
}

class _WeightGoalDialogState extends ConsumerState<WeightGoalDialog> {
  late final TextEditingController _goal;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _goal = TextEditingController(
      text:
          ref
              .read(memberPlanPreferencesProvider)
              .value
              ?.number('target_weight_kg')
              ?.toStringAsFixed(1) ??
          '',
    );
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  Future<void> _save({bool clear = false}) async {
    if (_saving) return;
    final kg = double.tryParse(_goal.text.replaceAll(',', '.'));
    if (!clear && kg == null) {
      setState(() => _error = 'Ingresa tu meta en kg.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(memberPlanPreferencesProvider.notifier)
        .saveWeightGoal(clear ? null : kg);
    if (!mounted) return;
    if (result.esExito) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _saving = false;
      _error = result.falloOnull?.mensaje;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tu meta de peso'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Se guarda en tu perfil y se sincroniza cuando haya conexión.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _goal,
            enabled: !_saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Meta (kg)',
              errorText: _error,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: _saving ? null : () => _save(clear: true),
        child: const Text('Quitar meta'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Guardando…' : 'Guardar meta'),
      ),
    ],
  );
}

class WeightOverviewChart extends StatelessWidget {
  const WeightOverviewChart({super.key, required this.points});
  final List<WeightPoint> points;
  static String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} ${attendanceMonths[d.month - 1].substring(0, 3)}';
  @override
  Widget build(BuildContext context) => Semantics(
    excludeSemantics: true,
    label:
        '${points.length} registros de peso. Primero: ${points.first.kg} kg, ${date(points.first.day)}. Último: ${points.last.kg} kg, ${date(points.last.day)}.',
    child: Column(
      children: [
        LayoutBuilder(
          builder: (_, c) {
            final height = 125 + MediaQuery.textScalerOf(context).scale(12);
            final painter = _WeightOverviewPainter(
              points,
              Size(c.maxWidth, height),
            );
            final labelWidth = math.min(
              c.maxWidth,
              MediaQuery.textScalerOf(context).scale(65),
            );
            return SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned.fill(child: CustomPaint(painter: painter)),
                  for (final i in {0, points.length - 1})
                    Positioned(
                      left: (painter.positions[i].dx - labelWidth / 2).clamp(
                        0,
                        c.maxWidth - labelWidth,
                      ),
                      top: (painter.positions[i].dy - 30).clamp(0, height - 30),
                      child: Container(
                        width: labelWidth,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF091116),
                          border: Border.all(
                            color: memberGold.withValues(alpha: .7),
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${points[i].kg.toStringAsFixed(1)} kg',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 7),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              date(points.first.day),
              style: const TextStyle(fontSize: 9, color: Color(0xFFBEC8CE)),
            ),
            if (points.length > 2)
              Text(
                date(points[points.length ~/ 2].day),
                style: const TextStyle(fontSize: 9, color: Color(0xFFBEC8CE)),
              ),
            if (points.length > 1)
              Text(
                date(points.last.day),
                style: const TextStyle(fontSize: 9, color: Color(0xFFBEC8CE)),
              ),
          ],
        ),
      ],
    ),
  );
}

class _WeightOverviewPainter extends CustomPainter {
  _WeightOverviewPainter(this.points, this.dimensions) {
    final low = points.map((p) => p.kg).reduce(math.min) - 1;
    final high = points.map((p) => p.kg).reduce(math.max) + 1;
    final first = points.first.day.millisecondsSinceEpoch;
    final range = math.max(1, points.last.day.millisecondsSinceEpoch - first);
    positions = [
      for (final p in points)
        Offset(
          points.length == 1
              ? dimensions.width / 2
              : 5 +
                    (dimensions.width - 10) *
                        (p.day.millisecondsSinceEpoch - first) /
                        range,
          30 + (dimensions.height - 40) * (1 - (p.kg - low) / (high - low)),
        ),
    ];
    for (var i = 0; i < positions.length; i++) {
      i == 0
          ? line.moveTo(positions[i].dx, positions[i].dy)
          : line.lineTo(positions[i].dx, positions[i].dy);
    }
    area.addPath(line, Offset.zero);
    area.lineTo(positions.last.dx, dimensions.height - 5);
    area.lineTo(positions.first.dx, dimensions.height - 5);
    area.close();
    fill.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        memberGold.withValues(alpha: .4),
        memberGold.withValues(alpha: .02),
      ],
    ).createShader(Offset.zero & dimensions);
  }
  final List<WeightPoint> points;
  final Size dimensions;
  late final List<Offset> positions;
  final Path line = Path(), area = Path();
  final Paint stroke = Paint()
    ..color = memberGold
    ..strokeWidth = 2.5
    ..style = PaintingStyle.stroke;
  final Paint fill = Paint();
  final Paint ring = Paint()..color = memberGold;
  final Paint center = Paint()..color = const Color(0xFF091116);
  final Paint axis = Paint()
    ..color = const Color(0xFF41505A)
    ..strokeWidth = 1;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(5, size.height - 5),
      Offset(size.width - 5, size.height - 5),
      axis,
    );
    canvas.drawPath(area, fill);
    canvas.drawPath(line, stroke);
    for (final index in {0, points.length ~/ 2, points.length - 1}) {
      canvas.drawCircle(positions[index], 4.5, ring);
      canvas.drawCircle(positions[index], 2, center);
    }
  }

  @override
  bool shouldRepaint(covariant _WeightOverviewPainter old) =>
      old.points != points || old.dimensions != dimensions;
}
