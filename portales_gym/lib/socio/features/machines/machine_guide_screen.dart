import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'machine_animation.dart';
import 'machine_guide_catalog.dart';

class MachineGuideScreen extends StatelessWidget {
  const MachineGuideScreen({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    final entry = MachineGuideCatalog.byCode(code);
    return Scaffold(
      appBar: AppBar(title: const Text('Guía de la máquina')),
      body: entry == null
          ? const Center(child: Text('Esta guía no está en el catálogo.'))
          : MobilePage(
              children: [
                MobileHeading(title: entry.name, description: entry.summary),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Chip(label: Text(entry.code)),
                    Chip(label: Text(entry.zone)),
                  ],
                ),
                const SizedBox(height: 12),
                if (entry.provisional) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Image.asset(
                        entry.thumbnail,
                        fit: BoxFit.cover,
                        semanticLabel: 'Ilustración del equipo por confirmar',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Reconstrucción aproximada a partir de tus fotografías.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                ],
                if (entry.provisional)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.help_outline,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Identificación provisional',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Confirma con el entrenador el tipo de máquina, el recorrido y los seguros. La demostración se añadirá al confirmar esta información.',
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Qué se observa en tus fotos',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          for (final item in entry.evidence)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text('• $item'),
                            ),
                        ],
                      ),
                    ),
                  )
                else
                  MachineDemonstration(machineCode: entry.code),
                const SizedBox(height: 16),
                Text(
                  'Guía ilustrativa del equipo fotografiado. Los ajustes concretos se confirman con el entrenador.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
