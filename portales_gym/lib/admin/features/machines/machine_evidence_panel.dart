import 'package:flutter/material.dart';

import '../../../socio/features/machines/tutorial_link.dart';

class MachineEvidencePanel extends StatelessWidget {
  const MachineEvidencePanel({super.key, required this.evidence});
  final Map<String, dynamic> evidence;
  Iterable<Map<String, dynamic>> records(String key) =>
      (evidence[key] as List? ?? const []).cast<Map<String, dynamic>>();
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ficha investigada · inventario abierto',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            evidence['confidence'] == 'confirmed_from_placard'
                ? 'Tipo identificado por la placa. Estado mecánico aún por verificar.'
                : 'Identificación provisional por la forma. Confirmar tipo, recorrido y seguros.',
          ),
          const Text(
            'Dos fotos vinculadas a un solo equipo. No se cuentan máquinas del fondo.',
          ),
          const SizedBox(height: 8),
          Text(evidence['function'] as String? ?? ''),
          for (final raw in records('exercises')) ...[
            const SizedBox(height: 8),
            Text(
              raw['name'] as String,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text('Principales: ${(raw['primary'] as List).join(', ')}'),
            Text('Secundarios: ${(raw['secondary'] as List).join(', ')}'),
          ],
          const SizedBox(height: 12),
          const Text(
            'Videos de equipo equivalente: marca, ajustes y seguros pueden diferir. Active Life no es Life Fitness.',
          ),
          for (final raw in records('videos')) ...[
            Text('${raw['title']} · ${raw['author']}'),
            TutorialLink(url: raw['url'] as String),
          ],
          for (final item in evidence['pending'] as List? ?? const [])
            Text('Por confirmar: $item'),
        ],
      ),
    ),
  );
}
