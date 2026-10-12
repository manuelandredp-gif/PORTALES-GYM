import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'training_providers.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text('Tu progreso', style: Theme.of(context).textTheme.headlineMedium),
      const Text('Historial de sesiones sincronizadas con tu gimnasio.'),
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
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Aún no hay sesiones sincronizadas.'),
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
