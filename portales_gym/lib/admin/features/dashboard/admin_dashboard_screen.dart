import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/gym_dashboard.dart';
import '../../../design_system/design_system.dart';
import '../auth/rol_panel.dart';
import 'dashboard_charts.dart';
import 'dashboard_providers.dart';
import 'retention_section.dart';

/// Dashboard, asistencia y retención (§7) con datos reales del gimnasio.
/// Solo admin/owner: el servidor rechaza al coach.
class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key, required this.rol});
  final RolPanel rol;
  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  int _days = 28;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    if (widget.rol == RolPanel.coach) {
      return Padding(
        padding: const EdgeInsets.all(AppEspaciado.xxl),
        child: Text(
          'Las métricas del gimnasio las consulta administración.',
          style: textos.bodyLarge,
        ),
      );
    }
    final dashboard = ref.watch(gymDashboardProvider(_days));
    return ListView(
      padding: const EdgeInsets.all(AppEspaciado.xxl),
      children: [
        Wrap(
          spacing: AppEspaciado.m,
          runSpacing: AppEspaciado.m,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Dashboard', style: textos.headlineMedium),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 7, label: Text('7 días')),
                ButtonSegment(value: 28, label: Text('28 días')),
                ButtonSegment(value: 90, label: Text('90 días')),
              ],
              selected: {_days},
              onSelectionChanged: (s) => setState(() => _days = s.first),
            ),
            IconButton(
              tooltip: 'Actualizar métricas',
              onPressed: () => ref.invalidate(gymDashboardProvider(_days)),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: AppEspaciado.l),
        dashboard.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                error is Failure
                    ? error.mensaje
                    : 'No se pudieron cargar las métricas.',
              ),
              TextButton(
                onPressed: () => ref.invalidate(gymDashboardProvider(_days)),
                child: const Text('Reintentar'),
              ),
            ],
          ),
          data: (data) => _Content(data: data, rol: widget.rol),
        ),
      ],
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.data, required this.rol});
  final GymDashboard data;
  final RolPanel rol;

  @override
  Widget build(BuildContext context) {
    final k = data.kpis;
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Datos al ${DateFormat('dd/MM/yyyy').format(data.today)} · últimos ${data.days} días',
          style: textos.bodySmall,
        ),
        const SizedBox(height: AppEspaciado.m),
        Wrap(
          spacing: AppEspaciado.m,
          runSpacing: AppEspaciado.m,
          children: [
            _Kpi(
              'Socios activos',
              '${k.activeMembers}',
              'con membresía vigente hoy',
            ),
            _Kpi('Visitas hoy', '${k.visitsToday}', 'entradas registradas'),
            _Kpi(
              'Presentes ahora',
              '${k.estimatedPresentNow}',
              'estimado: llegadas de los últimos 90 min',
            ),
            _Kpi(
              'Adherencia media',
              k.avgAdherencePct == null ? '—' : '${k.avgAdherencePct} %',
              '${k.membersWithPlan} socios con días planificados',
            ),
            _Kpi(
              'Riesgo alto',
              '${k.riskHigh}',
              'según reglas ${data.rules.validatedByOwner ? 'validadas' : 'sin validar'}',
            ),
            _Kpi(
              'Riesgo medio',
              '${k.riskMedium}',
              'según reglas ${data.rules.validatedByOwner ? 'validadas' : 'sin validar'}',
            ),
            _Kpi(
              'Vencen en 7 días',
              '${k.expiringIn7Days}',
              'membresías sin renovación',
            ),
          ],
        ),
        const SizedBox(height: AppEspaciado.xxxl),
        Text('Asistencia', style: textos.titleLarge),
        const SizedBox(height: AppEspaciado.s),
        AttendanceBars(days: data.attendance),
        const SizedBox(height: AppEspaciado.xxxl),
        Text('Llegadas por hora', style: textos.titleLarge),
        const Text(
          'Promedio de entradas por día de la semana y hora local en el periodo. No hay aforo registrado, así que no se muestra un porcentaje de ocupación.',
        ),
        const SizedBox(height: AppEspaciado.s),
        OccupancyGrid(cells: data.occupancy),
        const SizedBox(height: AppEspaciado.xxxl),
        Text('Retención', style: textos.titleLarge),
        const SizedBox(height: AppEspaciado.s),
        RetentionSection(data: data, rol: rol),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.label, this.value, this.detail);
  final String label, value, detail;
  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 180, maxWidth: 240),
      child: Card(
        color: AppColores.superficie1,
        child: Padding(
          padding: const EdgeInsets.all(AppEspaciado.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textos.labelLarge),
              const SizedBox(height: AppEspaciado.xs),
              Text(value, style: textos.headlineMedium),
              Text(detail, style: textos.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
