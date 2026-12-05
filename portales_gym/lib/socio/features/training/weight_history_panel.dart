import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/feature_providers.dart';
import '../nutrition/nutrition_extras.dart';
import '../nutrition/nutrition_controller.dart';

class WeightHistoryPanel extends ConsumerStatefulWidget {
  const WeightHistoryPanel({super.key, this.formOnly = false});
  final bool formOnly;
  @override
  ConsumerState<WeightHistoryPanel> createState() => _WeightHistoryPanelState();
}

class _WeightHistoryPanelState extends ConsumerState<WeightHistoryPanel> {
  final _weight = TextEditingController();
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final kg = double.tryParse(_weight.text.replaceAll(',', '.'));
    if (kg == null || !kg.isFinite || kg < 20 || kg > 400) {
      setState(() => _error = 'Ingresa un peso entre 20 y 400 kg.');
      return;
    }
    final repo = ref.read(nutritionExtrasRepositoryProvider);
    if (repo == null) return;
    final member = ref.read(memberContextProvider).value;
    final date = gymToday(
      ref.read(clockProvider),
      timezone: member?.gymTimezone ?? 'America/Lima',
    );
    final day =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await repo.recordWeight(day, kg);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = result.falloOnull?.mensaje;
    });
    if (result.esExito) {
      _weight.clear();
      ref.invalidate(weightHistoryProvider);
      ref.invalidate(nutritionControllerProvider);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.formOnly) ...[
            Text(
              'Tu peso, en perspectiva',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Cada registro actualiza la estimación de calorías y el plan. Un registro diario; puedes corregirlo.',
            ),
            const SizedBox(height: 16),
            ref
                .watch(weightHistoryProvider)
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => TextButton(
                    onPressed: () => ref.invalidate(weightHistoryProvider),
                    child: const Text('Reintentar historial de peso'),
                  ),
                  data: (rows) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (rows.isEmpty)
                        const Text('Aún no registraste tu peso.'),
                      if (rows.isNotEmpty) ...[
                        Semantics(
                          label:
                              'Tendencia de peso. ${rows.length} mediciones. Último peso ${rows.last['weight_kg']} kg.',
                          child: SizedBox(
                            height: 140,
                            child: CustomPaint(
                              painter: WeightTrendPainter(
                                rows,
                                Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                        for (final row in rows.reversed.take(7))
                          Text(
                            '${row['measured_on']} · ${row['weight_kg']} kg',
                          ),
                      ],
                    ],
                  ),
                ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _weight,
            enabled: !_saving,
            decoration: InputDecoration(
              labelText: 'Peso de hoy (kg)',
              prefixIcon: const Icon(Icons.monitor_weight_outlined),
              errorText: _error,
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving ? 'Actualizando…' : 'Registrar peso y recalcular',
            ),
          ),
        ],
      ),
    ),
  );
}

class WeightTrendPainter extends CustomPainter {
  WeightTrendPainter(this.rows, this.color);
  final List<Map<String, dynamic>> rows;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (rows.isEmpty) return;
    final weights = rows
        .map((r) => (r['weight_kg'] as num).toDouble())
        .toList();
    final low = weights.reduce(math.min) - 1,
        high = weights.reduce(math.max) + 1;
    final times = rows
        .map(
          (r) =>
              DateTime.parse(r['measured_on'] as String).millisecondsSinceEpoch
                  .toDouble(),
        )
        .toList();
    final range = math.max(1.0, times.last - times.first);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (var i = 0; i < weights.length; i++) {
      final p = Offset(
        rows.length == 1
            ? size.width / 2
            : 8 + (size.width - 16) * (times[i] - times.first) / range,
        8 + (size.height - 16) * (1 - (weights[i] - low) / (high - low)),
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawCircle(p, 4, Paint()..color = color);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant WeightTrendPainter old) =>
      old.rows != rows || old.color != color;
}
