import 'package:flutter/material.dart';

import '../theme/mobile_style.dart';
import 'gym_visuals.dart';

class MobilePage extends StatelessWidget {
  const MobilePage({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      top: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          MobileStyle.of(context).pageInset,
          0,
          MobileStyle.of(context).pageInset,
          MobileStyle.of(context).pageInset,
        ),
        children: children,
      ),
    );
    if (GymBackdrop.present(context)) return content;
    final hero = children.whereType<GymHero>().firstOrNull;
    return GymBackdrop(
      image: hero?.image ?? GymImages.background,
      child: content,
    );
  }
}

class MobileHeading extends StatelessWidget {
  const MobileHeading({super.key, required this.title, this.description});
  final String title;
  final String? description;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MobileStyle.of(context).sectionGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        if (description != null) ...[
          const SizedBox(height: 12),
          Text(
            description!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    ),
  );
}

/// Panel translúcido oscuro con borde, compartido por las vistas móviles.
class MobileFeaturePanel extends StatelessWidget {
  const MobileFeaturePanel({super.key, required this.child, this.calm = false});
  final Widget child;
  final bool calm;
  @override
  Widget build(BuildContext context) {
    final tokens = MobileStyle.of(context);
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface.withValues(alpha: .94),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.featureRadius),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: EdgeInsets.all(tokens.pageInset), child: child),
    );
  }
}

class MobileEmptyState extends StatelessWidget {
  const MobileEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });
  final IconData icon;
  final String title, detail;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: MobileStyle.of(context).sectionGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Icon(
            icon,
            size: 40,
            color: Theme.of(context).colorScheme.secondary,
          ),
        ),
        const SizedBox(height: 20),
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Text(detail, style: Theme.of(context).textTheme.bodyMedium),
        if (action != null) ...[const SizedBox(height: 24), action!],
      ],
    ),
  );
}

class MobileActionRow extends StatelessWidget {
  const MobileActionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
    this.image,
    this.eyebrow,
  });
  final IconData icon;
  final String title, detail;
  final String? image, eyebrow;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      color: Theme.of(context).colorScheme.surface,
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (image != null &&
                  MediaQuery.textScalerOf(context).scale(16) <= 24)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    image!,
                    width: 76,
                    height: 84,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    cacheWidth: 200,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Icon(
                    icon,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (eyebrow != null) ...[
                      Text(
                        eyebrow!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(detail, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    ),
  );
}
