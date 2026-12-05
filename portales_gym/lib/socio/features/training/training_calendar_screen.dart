import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/domain/services/training_schedule.dart';
import '../../../data/feature_providers.dart';
import '../../../design_system/design_system.dart';
import 'training_providers.dart';

class TrainingCalendarScreen extends ConsumerStatefulWidget {
  const TrainingCalendarScreen({super.key});

  @override
  ConsumerState<TrainingCalendarScreen> createState() =>
      _TrainingCalendarScreenState();
}

class _TrainingCalendarScreenState
    extends ConsumerState<TrainingCalendarScreen> {
  String? _busyId;
  String? _message;

  Future<void> _reschedule(PlannedTrainingSession entry) async {
    final timezone =
        ref.read(memberContextProvider).value?.gymTimezone ?? 'America/Lima';
    final today = DateUtils.dateOnly(
      gymToday(ref.read(clockProvider), timezone: timezone),
    );
    final lastDate = DateUtils.addDaysToDate(today, 365);
    final current = DateUtils.dateOnly(entry.date);
    final initial = current.isBefore(today)
        ? today
        : current.isAfter(lastDate)
        ? lastDate
        : current;
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: lastDate,
      initialDate: initial,
      helpText: 'Reprogramar sesión',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _busyId = entry.id;
      _message = null;
    });
    try {
      await Supabase.instance.client.rpc(
        'reschedule_my_training_entry',
        params: {
          'p_entry': entry.id,
          'p_next_date': DateFormat('yyyy-MM-dd').format(picked),
        },
      );
      if (!mounted) return;
      ref.invalidate(trainingCalendarProvider);
      setState(() => _message = 'Sesión reprogramada.');
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() => _message = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'No se pudo reprogramar. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Calendario de entrenamiento')),
    body: MobilePage(
      children: [
        const Text(
          'Se muestran tus sesiones desde hace dos semanas. Los descansos planificados cuentan como parte de tu plan. Reprogramar conserva el registro original y revisa la recuperación.',
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_message!),
          ),
        const SizedBox(height: 12),
        ref
            .watch(trainingCalendarProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => TextButton(
                onPressed: () => ref.invalidate(trainingCalendarProvider),
                child: const Text('Reintentar calendario'),
              ),
              data: (entries) => entries.isEmpty
                  ? const MobileEmptyState(
                      icon: Icons.calendar_month_outlined,
                      title: 'Aún no hay sesiones fechadas',
                      detail: 'Tu entrenador puede publicar un programa con fechas desde el panel.',
                    )
                  : Column(
                      children: [
                        for (final entry in entries)
                          Card(
                            child: ListTile(
                              leading: Icon(_icon(entry.state)),
                              title: Text(
                                DateFormat(
                                  'EEEE d MMMM',
                                  'es',
                                ).format(entry.date),
                              ),
                              subtitle: Text(entry.state.label),
                              trailing:
                                  entry.state ==
                                          PlannedSessionState.scheduled ||
                                      entry.state ==
                                          PlannedSessionState.rescheduled
                                  ? TextButton(
                                      onPressed: _busyId == entry.id
                                          ? null
                                          : () => _reschedule(entry),
                                      child: Text(
                                        _busyId == entry.id
                                            ? 'Guardando…'
                                            : 'Mover',
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
            ),
      ],
    ),
  );

  static IconData _icon(PlannedSessionState state) => switch (state) {
    PlannedSessionState.completed => Icons.check_circle_outline,
    PlannedSessionState.plannedRest => Icons.hotel_outlined,
    PlannedSessionState.skipped => Icons.remove_circle_outline,
    PlannedSessionState.rescheduled => Icons.event_repeat_outlined,
    PlannedSessionState.scheduled => Icons.event_available_outlined,
  };
}
