import 'package:flutter/material.dart';

import '../theme/mobile_style.dart';
import '../theme/tema_socio.dart';

class MobilePage extends StatelessWidget {
  const MobilePage({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ListView(
      padding: EdgeInsets.all(MobileStyle.of(context).pageInset),
      children: children,
    ),
  );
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

/// Una pieza protagonista, con su propio contraste de tinta sobre tiza/amarillo.
class MobileFeaturePanel extends StatelessWidget {
  const MobileFeaturePanel({super.key, required this.child, this.calm = false});
  final Widget child;
  final bool calm;
  @override
  Widget build(BuildContext context) {
    final tokens = MobileStyle.of(context);
    final light = TemaSocio.claro;
    return Theme(
      data: light,
      child: DefaultTextStyle(
        style: light.textTheme.bodyMedium!,
        child: IconTheme(
          data: IconThemeData(color: light.colorScheme.onSurface),
          child: Material(
            color: calm ? light.scaffoldBackgroundColor : tokens.featureSurface,
            borderRadius: BorderRadius.circular(tokens.featureRadius),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.all(tokens.pageInset),
              child: child,
            ),
          ),
        ),
      ),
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
  });
  final IconData icon;
  final String title, detail;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileStyle.of(context).cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
