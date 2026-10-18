import 'weight_history_panel.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import 'training_providers.dart';
import '../../../design_system/design_system.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MobilePage(
    children: [
      const MobileHeading(
        title: 'Tu progreso',
        description: 'Cada sesión cuenta. Aquí encuentras las que has sincronizado con tu gimnasio.',
      ),
      const WeightHistoryPanel(),
      const SizedBox(height: 24),
      MobileActionRow(
        icon: Icons.local_fire_department_outlined,
        title: 'Tus días en el gym',
        detail: 'Mira tu calendario de asistencia y celebra tu constancia.',
        onTap: () => context.push('/asistencia'),
      ),
      ref
          .watch(workoutHistoryProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => FilledButton(
              onPressed: () => ref.invalidate(workoutHistoryProvider),
              child: const Text('Reintentar'),
            ),
            data: (rows) => Column(
              children: [
                if (rows.isEmpty)
                  const MobileEmptyState(
                    icon: Icons.insights,
                    title: 'Tu historia empieza con una sesión',
                    detail: 'Registra tus series desde tu rutina. Al sincronizar, aparecerán aquí.',
                  ),
                for (final row in rows)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.fitness_center),
                      title: Text(
                        DateFormat(
                          'dd/MM/yyyy HH:mm',
                        ).format(DateTime.parse(row['started_at']).toLocal()),
                      ),
                      subtitle: Text(
                        row['finished_at'] == null
                            ? 'Sesión en curso'
                            : 'Sesión completada',
                      ),
                    ),
                  ),
              ],
            ),
          ),
    ],
  );
}
