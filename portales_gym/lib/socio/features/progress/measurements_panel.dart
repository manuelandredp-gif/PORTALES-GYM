import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/progress.dart';
import 'progress_providers.dart';
import 'progress_trend_chart.dart';

final _day = DateFormat('dd/MM/yyyy');

String _value(double v) =>
    (v == v.roundToDouble()
            ? v.toInt().toString()
            : v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), ''))
        .replaceAll('.', ',');

/// Medidas corporales: registro del día, gráfico por medida e historial.
class MeasurementsPanel extends ConsumerStatefulWidget {
  const MeasurementsPanel({super.key});
  @override
  ConsumerState<MeasurementsPanel> createState() => _MeasurementsPanelState();
}

class _MeasurementsPanelState extends ConsumerState<MeasurementsPanel> {
  final _fields = {
    for (final kind in MeasurementKind.values) kind: TextEditingController(),
  };
  MeasurementKind _chart = MeasurementKind.waist;
  bool _saving = false;
  String? _error, _message;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final values = <MeasurementKind, double>{};
    for (final MapEntry(key: kind, value: controller) in _fields.entries) {
      final text = controller.text.trim().replaceAll(',', '.');
      if (text.isEmpty) continue;
      final value = double.tryParse(text);
      final problem = value == null
          ? '${kind.label}: escribe un número.'
          : kind.validate(value);
      if (problem != null) {
        setState(() => _error = problem);
        return;
      }
      values[kind] = value!;
    }
    if (values.isEmpty) {
      setState(() => _error = 'Escribe al menos una medida.');
      return;
    }
    setState(() {
      _saving = true;
      _error = _message = null;
    });
    final result = await ref
        .read(progressRepositoryProvider)
        .saveMeasurement(progressToday(ref), values);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = result.falloOnull?.mensaje;
      if (result.esExito) {
        _message = 'Medidas guardadas.';
        for (final c in _fields.values) {
          c.clear();
        }
        _chart = values.keys.first;
      }
    });
    if (result.esExito) ref.invalidate(progressProvider);
  }

  Future<void> _delete(BodyMeasurement row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar estas medidas?'),
        content: Text(
          'Se borrarán las medidas del ${_day.format(row.measuredOn)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    final result = await ref
        .read(progressRepositoryProvider)
        .deleteMeasurement(row.measuredOn);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = result.falloOnull?.mensaje;
      _message = result.esExito ? 'Medidas borradas.' : null;
    });
    if (result.esExito) ref.invalidate(progressProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tus medidas', style: theme.textTheme.titleLarge),
            const Text(
              'Registra las que quieras; una fila por día que puedes corregir.',
            ),
            const SizedBox(height: 12),
            ref
                .watch(progressProvider)
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (error, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        error is Failure
                            ? error.mensaje
                            : 'No se pudieron cargar tus medidas.',
                      ),
                      TextButton(
                        onPressed: () => ref.invalidate(progressProvider),
                        child: const Text('Reintentar medidas'),
                      ),
                    ],
                  ),
                  data: (snapshot) => _History(
                    snapshot: snapshot,
                    chart: _chart,
                    onChart: (kind) => setState(() => _chart = kind),
                    onDelete: _saving || snapshot.fromCache ? null : _delete,
                  ),
                ),
            const SizedBox(height: 16),
            Text('Medidas de hoy', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final kind in MeasurementKind.values)
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 140,
                      maxWidth: 220,
                    ),
                    child: TextField(
                      controller: _fields[kind],
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: '${kind.label} (${kind.unit})',
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(_message!),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Guardando…' : 'Guardar medidas'),
            ),
          ],
        ),
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History({
    required this.snapshot,
    required this.chart,
    required this.onChart,
    required this.onDelete,
  });
  final ProgressSnapshot snapshot;
  final MeasurementKind chart;
  final ValueChanged<MeasurementKind> onChart;
  final ValueChanged<BodyMeasurement>? onDelete;

  @override
  Widget build(BuildContext context) {
    final rows = snapshot.measurements;
    final available = MeasurementKind.values
        .where((k) => rows.any((r) => r.values.containsKey(k)))
        .toList();
    final selected = available.contains(chart) ? chart : available.firstOrNull;
    final points = selected == null
        ? const <(DateTime, double)>[]
        : [
            for (final r in rows.reversed)
              if (r.values[selected] case final v?) (r.measuredOn, v),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.fromCache)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Sin conexión: ves tus últimas medidas guardadas. Para registrar o borrar necesitas internet.',
            ),
          ),
        if (rows.isEmpty) const Text('Aún no registraste medidas.'),
        if (selected != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final kind in available)
                ChoiceChip(
                  label: Text(kind.label),
                  selected: kind == selected,
                  onSelected: (_) => onChart(kind),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ProgressTrendChart(
            points: points,
            semanticLabel:
                'Tendencia de ${selected.label.toLowerCase()}: ${points.length} registros, último ${_value(points.last.$2)} ${selected.unit}'
                '${points.length > 1 ? ', cambio de ${_value(points.last.$2 - points.first.$2)} ${selected.unit} desde el primero' : ''}.',
          ),
          for (final row in rows.take(6))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_day.format(row.measuredOn)),
              subtitle: Text(
                row.values.entries
                    .map(
                      (e) => '${e.key.label} ${_value(e.value)} ${e.key.unit}',
                    )
                    .join(' · '),
              ),
              trailing: IconButton(
                tooltip: 'Borrar medidas del ${_day.format(row.measuredOn)}',
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete == null ? null : () => onDelete!(row),
              ),
            ),
        ],
      ],
    );
  }
}
