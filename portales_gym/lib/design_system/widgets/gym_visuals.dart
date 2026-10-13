import 'package:flutter/material.dart';

/// Fotografías decorativas locales; nunca representan la identidad del socio.
abstract final class GymImages {
  static const background = 'assets/images/gym-background.jpg';
  static const male = 'assets/images/athlete-male.jpg';
  static const female = 'assets/images/athlete-female.jpg';
  static const workoutLower = 'assets/images/workout-lower.jpg';
  static const workoutUpper = 'assets/images/workout-upper.jpg';
  static const security = 'assets/images/security.jpg';
  static const legPress = 'assets/images/leg-press.jpg';
  static const chicken = 'assets/images/meal-chicken.jpg';
  static String athlete(String? sex) => switch (sex) {
    'femenino' || 'female' || 'F' || 'mujer' || 'f' => female,
    'masculino' || 'male' || 'M' || 'hombre' || 'm' => male,
    _ => background,
  };
  static String? recipe(String name) {
    final normalized = name.toLowerCase();
    return normalized.contains('pollo') && normalized.contains('arroz')
        ? chicken
        : null;
  }
}

class GymBackdrop extends StatelessWidget {
  const GymBackdrop({
    super.key,
    required this.child,
    this.image = GymImages.background,
  });
  final Widget child;
  final String image;
  static bool present(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GymCanvas>() != null;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: dark),
        Image.asset(
          image,
          fit: BoxFit.fitWidth,
          alignment: Alignment.topRight,
          excludeFromSemantics: true,
          cacheWidth: 720,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                dark.withValues(alpha: .18),
                dark.withValues(alpha: .40),
                dark.withValues(alpha: .96),
              ],
              stops: const [0, .35, .78],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                dark.withValues(alpha: .87),
                dark.withValues(alpha: .52),
                dark.withValues(alpha: .12),
              ],
              stops: const [0, .54, 1],
            ),
          ),
        ),
        _GymCanvas(child: child),
      ],
    );
  }
}

class _GymCanvas extends InheritedWidget {
  const _GymCanvas({required super.child});
  @override
  bool updateShouldNotify(_GymCanvas oldWidget) => false;
}

class GymHero extends StatelessWidget {
  const GymHero({
    super.key,
    required this.title,
    required this.description,
    this.image = GymImages.background,
    this.icon,
    this.compact = false,
    this.accent,
    this.eyebrow,
  });
  final String title, description, image;
  final String? accent, eyebrow;
  final IconData? icon;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final large = MediaQuery.textScalerOf(context).scale(16) > 24;
    final yellow = accent ?? title.split(' ').last;
    final white = yellow.isEmpty
        ? title
        : title.substring(0, title.length - yellow.length).trimRight();
    return Padding(
      padding: EdgeInsets.only(top: 8, bottom: compact ? 12 : 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: large
              ? 0
              : compact
              ? 0
              : 130,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            if (eyebrow != null) ...[
              Text(
                eyebrow!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (icon != null) ...[
              Icon(icon, size: 40, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
            ],
            if (title.startsWith('Hola,'))
              Wrap(
                spacing: 8,
                children: [
                  if (white.isNotEmpty)
                    Text(white, style: theme.textTheme.displayMedium),
                  if (yellow.isNotEmpty)
                    Text(
                      yellow,
                      style: theme.textTheme.displayMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                ],
              )
            else ...[
              if (white.isNotEmpty)
                Text(white, style: theme.textTheme.displayMedium),
              if (white.isNotEmpty && yellow.isNotEmpty)
                const SizedBox(height: 4),
              if (yellow.isNotEmpty)
                Text(
                  yellow,
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
            const SizedBox(height: 12),
            FractionallySizedBox(
              widthFactor: large || compact ? 1 : .78,
              child: Text(
                description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GymPhotoCard extends StatelessWidget {
  const GymPhotoCard({
    super.key,
    required this.title,
    required this.detail,
    required this.image,
    required this.onTap,
    this.caption,
  });
  final String title, detail, image;
  final String? caption;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset(
            image,
            height: 160,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            cacheWidth: 720,
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (caption != null)
                        Text(
                          caption!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        detail,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.arrow_forward,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
