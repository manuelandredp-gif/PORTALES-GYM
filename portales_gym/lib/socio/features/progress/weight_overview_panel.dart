import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/attendance_history.dart';
import '../../../core/models/weight_trend.dart';
import '../../member_plan_preferences.dart';
import '../../widgets/member_feature_widgets.dart';
import '../nutrition/nutrition_extras.dart';
import '../training/weight_history_panel.dart';
import 'progress_overview_providers.dart';

class WeightOverviewPanel extends ConsumerWidget {
  const WeightOverviewPanel({super.key, this.summary = false});
  final bool summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final weight = ref.watch(weightTrendProvider);
    void register() => showMemberPanel(
      context,
      'Registrar peso',
      const WeightHistoryPanel(formOnly: true),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MemberPanel(
          flat: true,
          child: weight.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('No se pudo consultar tu historial de peso.'),
                TextButton(
                  onPressed: () => ref.invalidate(weightHistoryProvider),
                  child: const Text('Reintentar historial de peso'),
                ),
              ],
            ),
            data: (trend) => trend.points.isEmpty
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tu peso', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(
                        'Registra tu primer peso para ver su evolución.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  )
                : WeightOverviewContent(trend: trend),
          ),
        ),
        if (!summary) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: register,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Registrar peso'),
          ),
          const SizedBox(height: 12),
          _WeightGoal(trend: weight.value),
          if (weight.value case WeightTrend(:final points)
              when points.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Historial de peso', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            _WeightEntries(points: points),
          ],
        ],
      ],
    );
  }
}

class WeightOverviewContent extends StatelessWidget {
  const WeightOverviewContent({super.key, required this.trend});
  final WeightTrend trend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final change = trend.change!;
    final changeLabel =
        '${change > 0
            ? '+'
            : change < 0
            ? '−'
            : ''}'
        '${change.abs().toStringAsFixed(1)} kg';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tu peso', style: theme.textTheme.titleMedium),
        const SizedBox(height: 5),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              '${trend.current!.toStringAsFixed(1)} kg',
              style: theme.textTheme.displayMedium,
            ),
            if (trend.points.length > 1)
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: .08),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: .5),
                      ),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        changeLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Desde el primer registro',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 14),
        WeightOverviewChart(points: trend.points),
      ],
    );
  }
}

class _WeightGoal extends ConsumerWidget {
  const _WeightGoal({required this.trend});
  final WeightTrend? trend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(memberPlanPreferencesProvider);
    final rawGoal = preferences.value?.number('target_weight_kg');
    final goal =
        rawGoal != null && rawGoal.isFinite && rawGoal >= 20 && rawGoal <= 400
        ? rawGoal
        : null;
    final ratio = trend?.progressTo(goal);
    if (preferences.hasError) {
      return TextButton(
        onPressed: () => ref.invalidate(memberPlanPreferencesProvider),
        child: const Text('Reintentar carga de tu meta'),
      );
    }
    if (!preferences.hasValue) return const SizedBox.shrink();
    return MemberShortcut(
      icon: Icons.track_changes,
      title: goal == null ? 'Definir meta de peso' : 'Meta de peso',
      detail: goal == null
          ? null
          : '${goal.toStringAsFixed(1)} kg'
                '${ratio == null ? '' : ' · ${(ratio * 100).round()}% de la meta'}',
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => const WeightGoalDialog(),
      ),
    );
  }
}

class _WeightEntries extends StatelessWidget {
  const _WeightEntries({required this.points});
  final List<WeightPoint> points;

  List<Widget> _rows(Iterable<WeightPoint> entries) => [
    for (final point in entries)
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        title: Text(DateFormat('dd/MM/yyyy').format(point.day)),
        trailing: Text('${point.kg.toStringAsFixed(1)} kg'),
      ),
  ];

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ..._rows(points.reversed.take(5)),
      if (points.length > 5)
        ExpansionTile(
          title: const Text('Registros anteriores'),
          children: _rows(points.reversed.skip(5)),
        ),
    ],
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
      '${d.day} ${attendanceMonths[d.month - 1].substring(0, 3)}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final minimum = points.map((p) => p.kg).reduce(math.min);
    final maximum = points.map((p) => p.kg).reduce(math.max);
    final step = math.max(1.0, ((maximum - minimum + 1) / 3).ceilToDouble());
    final low = minimum.floorToDouble() - 1;
    final high = low + step * 4;
    final axisStyle = theme.textTheme.bodySmall?.copyWith(fontSize: 11);
    return Semantics(
      excludeSemantics: true,
      label:
          '${points.length} registros de peso. Primero: ${points.first.kg} kg, '
          '${date(points.first.day)}. Último: ${points.last.kg} kg, ${date(points.last.day)}.',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              for (var i = 0; i < 5; i++)
                SizedBox(
                  height: 27,
                  child: Text(
                    (high - i * step).toStringAsFixed(0),
                    style: axisStyle,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: 116,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _WeightOverviewPainter(
                      points: points,
                      low: low,
                      high: high,
                      lineColor: colors.primary,
                      gridColor: colors.outlineVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: points.length == 1
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
                  children: [
                    Text(date(points.first.day), style: axisStyle),
                    if (points.length > 1)
                      Text(date(points.last.day), style: axisStyle),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeightOverviewPainter extends CustomPainter {
  const _WeightOverviewPainter({
    required this.points,
    required this.low,
    required this.high,
    required this.lineColor,
    required this.gridColor,
  });
  final List<WeightPoint> points;
  final double low, high;
  final Color lineColor, gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 8.0;
    final bottom = size.height;
    final first = points.first.day.millisecondsSinceEpoch;
    final range = math.max(1, points.last.day.millisecondsSinceEpoch - first);
    final positions = [
      for (final point in points)
        Offset(
          points.length == 1
              ? size.width / 2
              : 4 +
                    (size.width - 8) *
                        (point.day.millisecondsSinceEpoch - first) /
                        range,
          top + (bottom - top) * (1 - (point.kg - low) / (high - low)),
        ),
    ];
    final grid = Paint()..color = gridColor.withValues(alpha: .65);
    for (var i = 0; i <= 4; i++) {
      final y = top + (bottom - top) * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final line = Path()..moveTo(positions.first.dx, positions.first.dy);
    for (final point in positions.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    final area = Path.from(line)
      ..lineTo(positions.last.dx, bottom)
      ..lineTo(positions.first.dx, bottom)
      ..close();
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: .30),
          lineColor.withValues(alpha: .02),
        ],
      ).createShader(Offset.zero & size);
    final stroke = Paint()
      ..color = lineColor
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(area, fill);
    canvas.drawPath(line, stroke);
    final dot = Paint()..color = lineColor;
    for (final i in {0, positions.length ~/ 2, positions.length - 1}) {
      canvas.drawCircle(positions[i], 3.5, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _WeightOverviewPainter old) =>
      old.points != points ||
      old.lineColor != lineColor ||
      old.gridColor != gridColor;
}
