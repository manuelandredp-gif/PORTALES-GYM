import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Guía general de un tipo de programa. Es contenido editorial fijo, no un
/// dato del socio: tu rutina real la calcula el plan según tu cuestionario.
class TrainingProgram {
  const TrainingProgram({
    required this.id,
    required this.name,
    required this.tagline,
    required this.image,
    required this.icon,
    required this.level,
    required this.frequency,
    required this.duration,
    required this.goal,
    required this.description,
    required this.muscles,
    required this.tips,
  });
  final String id, name, tagline, image, level, frequency, duration, goal;
  final String description;
  final IconData icon;
  final List<String> muscles, tips;
}

const trainingPrograms = <TrainingProgram>[
  TrainingProgram(
    id: 'volumen',
    name: 'Volumen',
    tagline: 'Gana masa muscular',
    image: 'assets/images/training-push.webp',
    icon: Icons.trending_up_rounded,
    level: 'Intermedio',
    frequency: '4–5 días por semana',
    duration: '8–12 semanas',
    goal: 'Aumentar masa muscular con más volumen y progresión de cargas.',
    description:
        'Series de 8 a 12 repeticiones por grupo muscular, buen descanso entre '
        'series y más comida de la que gastas.',
    muscles: ['Pecho', 'Espalda', 'Hombros', 'Piernas', 'Brazos'],
    tips: [
      'Sube el peso cuando completes todas las repeticiones con buena técnica.',
      'Duerme 7–9 horas: el músculo crece en el descanso.',
    ],
  ),
  TrainingProgram(
    id: 'definicion',
    name: 'Definición',
    tagline: 'Reduce grasa y marca',
    image: 'assets/images/training-pull.webp',
    icon: Icons.local_fire_department_outlined,
    level: 'Intermedio',
    frequency: '4–5 días por semana',
    duration: '6–10 semanas',
    goal: 'Reducir grasa corporal conservando el músculo.',
    description:
        'Fuerza para mantener la masa, cardio moderado y una alimentación en '
        'ligero déficit con suficiente proteína.',
    muscles: ['Cuerpo completo', 'Core', 'Piernas', 'Espalda'],
    tips: [
      'No recortes la proteína: protege tu masa muscular.',
      'Combina pesas con 2–3 sesiones de cardio suave.',
    ],
  ),
  TrainingProgram(
    id: 'fuerza',
    name: 'Fuerza',
    tagline: 'Mejora tu rendimiento',
    image: 'assets/images/leg-press.webp',
    icon: Icons.fitness_center_rounded,
    level: 'Avanzado',
    frequency: '3–4 días por semana',
    duration: '8–12 semanas',
    goal: 'Levantar más peso en los movimientos básicos.',
    description:
        'Pocas repeticiones (3 a 6) con cargas altas, descansos largos y '
        'ejercicios multiarticulares como prensa, press y remo.',
    muscles: ['Piernas', 'Pecho', 'Espalda', 'Hombros'],
    tips: [
      'Descansa 2–3 minutos entre series pesadas.',
      'Registra tus series: la fuerza se mide con números.',
    ],
  ),
  TrainingProgram(
    id: 'principiante',
    name: 'Principiante',
    tagline: 'Empieza en el gimnasio',
    image: 'assets/images/workout-upper.webp',
    icon: Icons.flag_outlined,
    level: 'Básico',
    frequency: '3 días por semana',
    duration: '4–8 semanas',
    goal: 'Aprender la técnica y crear el hábito.',
    description:
        'Máquinas guiadas y pesos moderados, pocas series y mucho enfoque en '
        'la técnica. Ideal si vuelves después de un tiempo.',
    muscles: ['Cuerpo completo'],
    tips: [
      'Escanea el QR de cada máquina para ver cómo usarla.',
      'Empieza ligero: la constancia importa más que el peso.',
    ],
  ),
];

class ProgramsScreen extends StatelessWidget {
  const ProgramsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Programas')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Text(
                  'Planes diseñados para tus objetivos.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                for (final program in trainingPrograms) ...[
                  _ProgramCard(program: program),
                  const SizedBox(height: 14),
                ],
                _CoachCalendarTile(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard({required this.program});
  final TrainingProgram program;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      label: 'Programa ${program.name}. ${program.tagline}',
      child: Material(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: InkWell(
          onTap: () => showProgramDetail(context, program),
          child: SizedBox(
            height: 132,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FractionallySizedBox(
                    widthFactor: .62,
                    child: Image.asset(
                      program.image,
                      fit: BoxFit.cover,
                      cacheWidth: 600,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [
                        colors.surface,
                        colors.surface,
                        Colors.transparent,
                      ],
                      stops: const [0, .4, 1],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  program.icon,
                                  size: 18,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    program.level,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(color: colors.primary),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              program.name,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              program.tagline,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CoachCalendarTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: ListTile(
        minVerticalPadding: 14,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        leading: Icon(Icons.event_note_outlined, color: colors.primary),
        title: const Text('Calendario de tu entrenador'),
        subtitle: const Text('Tus sesiones programadas'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/rutinas/calendario'),
      ),
    );
  }
}

Future<void> showProgramDetail(BuildContext context, TrainingProgram p) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => _ProgramDetail(program: p),
    );

class _ProgramDetail extends StatelessWidget {
  const _ProgramDetail({required this.program});
  final TrainingProgram program;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      shrinkWrap: true,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 150,
            child: Image.asset(
              program.image,
              fit: BoxFit.cover,
              cacheWidth: 800,
              excludeFromSemantics: true,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          program.name,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(program.description, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 16),
        _Fact(
          icon: Icons.flag_outlined,
          label: 'Objetivo',
          value: program.goal,
        ),
        _Fact(
          icon: Icons.calendar_today_outlined,
          label: 'Frecuencia',
          value: program.frequency,
        ),
        _Fact(
          icon: Icons.schedule_outlined,
          label: 'Duración',
          value: program.duration,
        ),
        _Fact(
          icon: Icons.accessibility_new_rounded,
          label: 'Grupos musculares',
          value: program.muscles.join(' · '),
        ),
        const SizedBox(height: 8),
        for (final tip in program.tips)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.check_circle_outline,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(tip, style: theme.textTheme.bodySmall)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text(
          'Es una guía general. Tu rutina personal se calcula con tu '
          'cuestionario; revísala con tu entrenador.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            context.go('/rutinas');
          },
          child: const Text('Ver mi rutina'),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                Text(value, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
