import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import 'home_weekly_goal.dart';

/// Tarjeta base del Inicio: fondo de tarjeta, borde suave y efecto al pulsar.
class HomeTile extends StatelessWidget {
  const HomeTile({
    super.key,
    required this.child,
    required this.onTap,
    required this.label,
    this.padding = const EdgeInsets.all(16),
    this.glow = false,
  });
  final Widget child;
  final VoidCallback onTap;
  final String label;
  final EdgeInsetsGeometry padding;

  /// Borde dorado con un brillo suave: solo para las tarjetas destacadas.
  final bool glow;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(MobileStyle.of(context).cardRadius);
    final tile = Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: glow
              ? colors.primary.withValues(alpha: .55)
              : colors.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: glow
          ? DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: .2),
                    blurRadius: 14,
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: tile,
            )
          : tile,
    );
  }
}

/// "Objetivo semanal": entrenamientos hechos / días de la rutina, con foto a un lado.
class WeeklyGoalCard extends StatelessWidget {
  const WeeklyGoalCard({
    super.key,
    required this.goal,
    required this.photo,
    required this.onTap,
  });
  final WeeklyGoal? goal;
  final String photo;
  final VoidCallback onTap;

  static String message(WeeklyGoal goal) => goal.done >= goal.goal
      ? '¡Meta cumplida esta semana!'
      : goal.done == 0
      ? 'Empieza tu semana con energía.'
      : 'Mantén la constancia.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final value = goal;
    final ratio = value == null ? 0.0 : (value.done / value.goal).clamp(0, 1);
    final percent = (ratio * 100).round();
    // Con letra grande el texto necesita todo el ancho: la foto se oculta.
    final showPhoto = MediaQuery.textScalerOf(context).scale(10) <= 13;
    final text = Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.track_changes, color: colors.primary, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Objetivo semanal',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value == null
                ? 'Prepara tu plan para medir tu semana.'
                : message(value),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          if (value != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${value.done}/${value.goal} entrenamientos',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Text('$percent%', style: theme.textTheme.labelMedium),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: ratio.toDouble(),
              backgroundColor: colors.surfaceContainerHigh,
              semanticsLabel: 'Objetivo semanal',
              semanticsValue: '$percent %',
            ),
          ] else
            Text(
              'Ver mi entrenamiento →',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.primary,
              ),
            ),
        ],
      ),
    );
    return HomeTile(
      label: value == null
          ? 'Objetivo semanal: prepara tu plan'
          : 'Objetivo semanal: ${value.done} de ${value.goal} entrenamientos, $percent %',
      onTap: onTap,
      glow: true,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          if (showPhoto)
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: 0,
              width: 132,
              child: ShaderMask(
                // La foto se funde con la tarjeta para que el texto siga legible.
                shaderCallback: (rect) => const LinearGradient(
                  colors: [Colors.transparent, Colors.black],
                  stops: [0, .55],
                ).createShader(rect),
                blendMode: BlendMode.dstIn,
                child: Image.asset(
                  photo,
                  fit: BoxFit.cover,
                  cacheWidth: 400,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsetsDirectional.only(end: showPhoto ? 104 : 0),
            child: text,
          ),
        ],
      ),
    );
  }
}

/// Un indicador: icono, número destacado y descripción.
class HomeStat extends StatelessWidget {
  const HomeStat({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String value, label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return HomeTile(
      label: '$label: $value',
      onTap: onTap,
      glow: true,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 22),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Acceso principal: icono amarillo, título y una línea de descripción.
class HomeAccessCard extends StatelessWidget {
  const HomeAccessCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.image,
  });
  final IconData icon;
  final String title, description;
  final String? image;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return HomeTile(
      label: '$title. $description',
      onTap: onTap,
      glow: true,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          if (image != null)
            Positioned.fill(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FractionallySizedBox(
                  widthFactor: .6,
                  heightFactor: 1,
                  child: Image.asset(
                    image!,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    cacheWidth: 360,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          if (image != null)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [
                      colors.surface,
                      colors.surface,
                      Colors.transparent,
                    ],
                    stops: const [0, .45, 1],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: colors.primary, size: 30),
                    const Spacer(),
                    const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Acceso secundario compacto (Logros, Mi tarjeta, Avisos).
class HomeShortcut extends StatelessWidget {
  const HomeShortcut({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge = 0,
  });
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final int badge;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return HomeTile(
      label: badge > 0 ? '$title: $badge sin leer' : title,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        children: [
          Badge(
            isLabelVisible: badge > 0,
            label: Text('$badge'),
            backgroundColor: theme.colorScheme.primary,
            textColor: theme.colorScheme.onPrimary,
            child: Icon(icon, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

/// Título de sección con acción opcional a la derecha.
class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle(this.title, {super.key, this.action});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ?action,
      ],
    ),
  );
}
