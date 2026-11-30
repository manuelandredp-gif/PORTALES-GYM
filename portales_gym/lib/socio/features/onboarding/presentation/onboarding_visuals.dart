import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';

typedef QuestionCopy = ({String title, String subtitle, IconData icon});

const questionCopy = <QuestionCopy>[
  (
    title: 'Un plan que empieza contigo.',
    subtitle: 'Cuéntanos qué buscas. Tus respuestas dan forma a tu entrenamiento y alimentación.',
    icon: Icons.auto_awesome_outlined,
  ),
  (
    title: '¿Qué quieres conseguir?',
    subtitle: 'Elige tu objetivo principal. Podrás revisarlo cuando tus prioridades cambien.',
    icon: Icons.flag_outlined,
  ),
  (
    title: 'Tu punto de partida.',
    subtitle: 'Estas medidas nos ayudan a estimar tus necesidades. Usa tus datos actuales.',
    icon: Icons.straighten_outlined,
  ),
  (
    title: 'Entrena a tu manera.',
    subtitle: 'Elige cómo repartir el trabajo de cada sesión.',
    icon: Icons.fitness_center_outlined,
  ),
  (
    title: '¿Cuál es tu experiencia?',
    subtitle: 'Ajustaremos la dificultad a tu nivel actual.',
    icon: Icons.trending_up_outlined,
  ),
  (
    title: 'Haz espacio para ti.',
    subtitle: 'Elige los días que puedes entrenar de forma constante.',
    icon: Icons.calendar_month_outlined,
  ),
  (
    title: '¿Dónde quieres enfocarte?',
    subtitle: 'Puedes elegir varias zonas. Mantendremos un entrenamiento equilibrado.',
    icon: Icons.accessibility_new_outlined,
  ),
  (
    title: 'Primero, tu bienestar.',
    subtitle: 'Comparte lo que tu entrenador debe tener en cuenta. Este paso puede requerir revisión profesional.',
    icon: Icons.health_and_safety_outlined,
  ),
  (
    title: 'Comidas a tu estilo.',
    subtitle: 'Tu plan respetará el tipo de alimentación que elijas.',
    icon: Icons.restaurant_outlined,
  ),
  (
    title: '¿Qué tienes a mano?',
    subtitle: 'Selecciona tus alimentos habituales. Los tendremos en cuenta al elegir recetas compatibles.',
    icon: Icons.kitchen_outlined,
  ),
  (
    title: 'Comer con tranquilidad.',
    subtitle: 'Revisa tus alergias con atención. Evitaremos los ingredientes que indiques.',
    icon: Icons.shield_outlined,
  ),
  (
    title: 'Así eres tú.',
    subtitle:
        'Revisa tus respuestas. Puedes volver atrás y ajustar cualquier dato.',
    icon: Icons.fact_check_outlined,
  ),
  (
    title: 'Demos el siguiente paso.',
    subtitle: 'Guardaremos tus respuestas y comprobaremos los planes disponibles para tu cuenta.',
    icon: Icons.auto_awesome_outlined,
  ),
  (
    title: 'Tu perfil está listo.',
    subtitle: 'Tus respuestas están guardadas. Consulta el estado de tus planes y empieza a tu ritmo.',
    icon: Icons.check_circle_outline,
  ),
];

class QuestionHero extends StatelessWidget {
  const QuestionHero({
    super.key,
    required this.step,
    this.position,
    this.total = 14,
  });
  final int step, total;
  final int? position;
  @override
  Widget build(BuildContext context) {
    final copy = questionCopy[step];
    final current = position ?? step + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              copy.icon,
              color: Theme.of(context).colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Text(
              'PASO $current / $total',
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Semantics(
          label: 'Paso $current de $total',
          child: ExcludeSemantics(
            child: Row(
              children: [
                for (var index = 0; index < total; index++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 3),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: index < current
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const SizedBox(height: 5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(copy.title, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 12),
        Text(copy.subtitle, style: Theme.of(context).textTheme.bodyMedium),
        SizedBox(height: MobileStyle.of(context).sectionGap),
      ],
    );
  }
}

class QuestionChoiceCard extends StatelessWidget {
  const QuestionChoiceCard({
    super.key,
    required this.label,
    required this.selected,
    required this.multiple,
    required this.onTap,
    this.subtitle,
    this.leadingIcon,
  });
  final String label;
  final String? subtitle;
  final IconData? leadingIcon;
  final bool selected, multiple;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: multiple ? null : selected,
    checked: multiple ? selected : null,
    child: Card(
      margin: EdgeInsets.zero,
      color: selected
          ? Theme.of(context).colorScheme.primary.withValues(alpha: .12)
          : Theme.of(context).colorScheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        side: BorderSide(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              if (leadingIcon != null) ...[
                ExcludeSemantics(
                  child: Icon(
                    leadingIcon,
                    size: 30,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.titleMedium),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ExcludeSemantics(
                child: Icon(
                  selected
                      ? Icons.check_circle
                      : multiple
                      ? Icons.add_circle_outline
                      : Icons.radio_button_unchecked,
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
